//! The state of exception propagation: a flag that is set while an exception propagates, and a
//! slot that holds the exception.
//!
//! Each task runs on a thread of its own, so both are thread-local. They use the initial-exec model:
//! an access is a fixed offset from the thread pointer and never allocates. Every module that uses
//! exceptions defines what it needs with the same linkonce definition, so the linker keeps one copy.

use inkwell::{
    basic_block::BasicBlock,
    context::Context,
    module::{Linkage, Module},
    types::BasicType,
    values::{FunctionValue, GlobalValue},
    GlobalVisibility, ThreadLocalMode,
};

use crate::{
    codegen::{llvm_index::LlvmTypedIndex, CodegenError},
    typesystem::EXCEPTION_TYPE,
};

pub const EXCEPTION_FLAG: &str = "__exception_active";
pub const EXCEPTION_SLOT: &str = "__exception";

/// The block that leaves a function with an exception. The dot keeps it apart from ST labels.
const EXCEPTION_EXIT: &str = "exception.exit";

/// Defines the flag in the given module, and the slot if `with_slot` is set, and returns an index
/// with both. Code that only passes exceptions on needs the flag only.
pub fn generate_exception_state<'ink>(
    module: &Module<'ink>,
    types: &LlvmTypedIndex<'ink>,
    with_slot: bool,
) -> Result<LlvmTypedIndex<'ink>, CodegenError> {
    let mut index = LlvmTypedIndex::default();
    let flag_type = module.get_context().i8_type().as_basic_type_enum();
    let slot = match with_slot {
        true => Some((EXCEPTION_SLOT, types.get_associated_type(EXCEPTION_TYPE)?)),
        false => None,
    };
    for (name, data_type) in [(EXCEPTION_FLAG, flag_type)].into_iter().chain(slot) {
        let global = module.add_global(data_type, None, name);
        global.set_initializer(&data_type.const_zero());
        define_task_local(global);
        index.associate_global(name, global)?;
    }
    Ok(index)
}

/// Returns the block that leaves `function` with an exception. It is created empty on first use; the
/// POU generator adds the return at the end of the function.
pub fn exception_exit_block<'ink>(context: &'ink Context, function: FunctionValue<'ink>) -> BasicBlock<'ink> {
    find_exception_exit_block(function)
        .unwrap_or_else(|| context.append_basic_block(function, EXCEPTION_EXIT))
}

pub fn find_exception_exit_block(function: FunctionValue<'_>) -> Option<BasicBlock<'_>> {
    function.get_basic_block_iter().find(|it| it.get_name().to_bytes() == EXCEPTION_EXIT.as_bytes())
}

fn define_task_local(global: GlobalValue) {
    global.set_linkage(Linkage::LinkOnceODR);
    global.set_visibility(GlobalVisibility::Default);
    global.set_thread_local_mode(Some(ThreadLocalMode::InitialExecTLSModel));
}
