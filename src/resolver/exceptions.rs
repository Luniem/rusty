//! Finds the implementations that can throw: an implementation can throw if it contains a THROW, or if
//! it calls an implementation that can throw.
//!
//! The resolver records the facts of each implementation of its unit. Once the annotations of all
//! units are merged, the closure over the calls of the whole project gives the implementations that
//! can throw. A THROW or call in the TRY clause of a statement with a CATCH clause does not count,
//! because the CATCH clause takes every exception from it. The analysis is otherwise conservative: an
//! indirect call counts as a call of every implementation that it can reach.

use plc_ast::{
    ast::{AstNode, AstStatement, CallStatement, Implementation},
    control_statements::{AstControlStatement, ThrowStatement},
    visitor::{AstVisitor, Walker},
};
use rustc_hash::FxHashSet;
use serde::{Deserialize, Serialize};

use crate::{
    index::{FxIndexMap, FxIndexSet, ImplementationType, Index},
    resolver::{AnnotationMap, AnnotationMapImpl},
};

/// What an implementation does that can make it throw
#[derive(Debug, Default, Serialize, Deserialize)]
pub struct ThrowFacts {
    /// the implementation contains a THROW
    throws: bool,
    /// the lowercase names of the implementations it calls
    callees: FxIndexSet<String>,
}

struct ThrowFactsCollector<'a> {
    index: &'a Index,
    annotations: &'a AnnotationMapImpl,
    facts: ThrowFacts,
}

impl ThrowFacts {
    pub fn collect(index: &Index, annotations: &AnnotationMapImpl, implementation: &Implementation) -> Self {
        let mut collector = ThrowFactsCollector { index, annotations, facts: ThrowFacts::default() };
        implementation.statements.iter().for_each(|it| collector.visit(it));
        collector.facts
    }

    pub fn is_empty(&self) -> bool {
        !self.throws && self.callees.is_empty()
    }
}

impl ThrowFactsCollector<'_> {
    fn add_call(&mut self, operator: &AstNode) {
        if let Some(callee) =
            self.annotations.get(operator).filter(|it| it.is_fnptr()).and_then(|it| it.qualified_name())
        {
            self.facts.callees.extend(indirect_call_targets(self.index, callee));
        } else if let Some(callee) = call_target(self.index, self.annotations, operator) {
            self.facts.callees.insert(callee.to_lowercase());
        }
    }
}

impl AstVisitor for ThrowFactsCollector<'_> {
    fn visit(&mut self, node: &AstNode) {
        if let Some(AstStatement::CallStatement(call)) =
            self.annotations.get_hidden_function_call(node).map(AstNode::get_stmt)
        {
            self.add_call(&call.operator);
        }
        node.walk(self)
    }

    fn visit_control_statement(&mut self, stmt: &AstControlStatement, _node: &AstNode) {
        let AstControlStatement::Try(try_statement) = stmt else { return stmt.walk(self) };

        // Skip the TRY clause if the CATCH clause takes its exceptions
        if try_statement.catch_block.is_none() {
            self.visit_statement_list(&try_statement.body);
        }
        if let Some(catch_block) = &try_statement.catch_block {
            self.visit_statement_list(&catch_block.body);
        }
        if let Some(finally_block) = &try_statement.finally_block {
            self.visit_statement_list(finally_block);
        }
    }

    fn visit_call_statement(&mut self, stmt: &CallStatement, _node: &AstNode) {
        self.add_call(&stmt.operator);
        stmt.walk(self)
    }

    fn visit_throw_statement(&mut self, stmt: &ThrowStatement, _node: &AstNode) {
        self.facts.throws = true;
        stmt.walk(self)
    }
}

/// Returns the name of the implementation that a direct call runs, found as codegen finds it
fn call_target(index: &Index, annotations: &AnnotationMapImpl, operator: &AstNode) -> Option<String> {
    let call_name = annotations.get_call_name(operator).or_else(|| operator.get_flat_reference_name())?;
    let pou = index
        .find_pou(call_name)
        .or_else(|| annotations.get_qualified_name(operator).and_then(|it| index.find_pou(it)));
    let implementation = pou.and_then(|it| it.find_implementation(index));
    Some(implementation.map(|it| it.get_call_name()).unwrap_or(call_name).to_string())
}

/// Returns the lowercase names of the implementations that an indirect call of `callee` can run: for a
/// method every method of the same name, for a function block body every function block body
pub fn indirect_call_targets(index: &Index, callee: &str) -> Vec<String> {
    let Some(target) = index.find_implementation_by_name(callee) else { return vec![] };
    let method_name = |name: &str| name.rsplit('.').next().unwrap_or(name).to_lowercase();
    index
        .get_implementations()
        .values()
        .filter(|it| match target.get_implementation_type() {
            ImplementationType::Method => {
                it.get_implementation_type() == &ImplementationType::Method
                    && method_name(it.get_call_name()) == method_name(callee)
            }
            implementation_type => it.get_implementation_type() == implementation_type,
        })
        .map(|it| it.get_call_name().to_lowercase())
        .collect()
}

/// Returns the lowercase names of all implementations that can throw
pub fn find_throwing_implementations(facts: &FxIndexMap<String, ThrowFacts>) -> FxHashSet<String> {
    // Callers of each implementation
    let mut callers: FxIndexMap<&str, Vec<&str>> = FxIndexMap::default();
    for (caller, it) in facts {
        for callee in &it.callees {
            callers.entry(callee.as_str()).or_default().push(caller.as_str());
        }
    }

    // From every THROW, mark the callers until no new implementation is found
    let mut throwing = FxHashSet::default();
    let mut pending: Vec<&str> =
        facts.iter().filter(|(_, it)| it.throws).map(|(name, _)| name.as_str()).collect();
    while let Some(name) = pending.pop() {
        if throwing.insert(name.to_string()) {
            pending.extend(callers.get(name).into_iter().flatten());
        }
    }
    throwing
}
