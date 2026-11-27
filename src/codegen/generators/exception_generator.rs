//! The state of exception propagation: a flag that is set while an exception propagates, and a
//! slot that holds the exception.
//!
//! Each task runs on a thread of its own, so both are thread-local. They use the initial-exec model:
//! an access is a fixed offset from the thread pointer and never allocates. Every module that uses
//! exceptions defines what it needs with the same linkonce definition, so the linker keeps one copy.
//!
//! An exception that leaves the code that C calls, such as a program that the runtime runs once per
//! cycle, stays pending. The C side takes it with `int __exception_take(EXCEPTION *target)`.

use inkwell::{
    basic_block::BasicBlock,
    context::Context,
    module::{Linkage, Module},
    types::{BasicType, BasicTypeEnum},
    values::{FunctionValue, GlobalValue, InstructionValue},
    AddressSpace, GlobalVisibility, IntPredicate, ThreadLocalMode,
};
use plc_diagnostics::diagnostics::INTERNAL_LLVM_ERROR;

use crate::{
    codegen::{llvm_index::LlvmTypedIndex, CodegenError},
    typesystem::EXCEPTION_TYPE,
};

pub const EXCEPTION_FLAG: &str = "__exception_active";
pub const EXCEPTION_SLOT: &str = "__exception";
pub const EXCEPTION_TAKE: &str = "__exception_take";

/// The block that leaves a function with an exception. The dot keeps it apart from ST labels.
const EXCEPTION_EXIT: &str = "exception.exit";

/// The branch weights that Clang gives `__builtin_expect`: the likely branch counts 2000, the other 1
const UNLIKELY_WEIGHT: u64 = 1;
const LIKELY_WEIGHT: u64 = 2000;

/// Defines the flag in the given module, and the slot and the take function if `with_slot` is set,
/// and returns an index with both globals. Code that only passes exceptions on needs the flag only.
pub fn generate_exception_state<'ink>(
    module: &Module<'ink>,
    types: &LlvmTypedIndex<'ink>,
    with_slot: bool,
) -> Result<LlvmTypedIndex<'ink>, CodegenError> {
    let mut index = LlvmTypedIndex::default();
    let flag_type = module.get_context().i8_type().as_basic_type_enum();
    let flag = define_task_local(module, &mut index, EXCEPTION_FLAG, flag_type)?;
    if with_slot {
        let slot_type = types.get_associated_type(EXCEPTION_TYPE)?;
        let slot = define_task_local(module, &mut index, EXCEPTION_SLOT, slot_type)?;
        generate_take_function(module, flag, slot, slot_type)?;
    }
    Ok(index)
}

/// Generates `int __exception_take(EXCEPTION *target)`: it returns 1 if an exception is pending and
/// 0 if not, copies a pending exception into `target` unless it is null, and clears the flag
fn generate_take_function<'ink>(
    module: &Module<'ink>,
    flag: GlobalValue<'ink>,
    slot: GlobalValue<'ink>,
    slot_type: BasicTypeEnum<'ink>,
) -> Result<(), CodegenError> {
    let context = module.get_context();
    let (flag_type, result_type) = (context.i8_type(), context.i32_type());
    let function_type = result_type.fn_type(&[context.ptr_type(AddressSpace::default()).into()], false);
    // Nothing in the module calls it, so it is weak, which the optimizer keeps, and not linkonce
    let function = module.add_function(EXCEPTION_TAKE, function_type, Some(Linkage::WeakODR));
    function.as_global_value().set_visibility(GlobalVisibility::Default);
    let target = function.get_first_param().expect(INTERNAL_LLVM_ERROR).into_pointer_value();
    let builder = context.create_builder();

    // Read and clear the flag
    let entry = context.append_basic_block(function, "entry");
    let copy = context.append_basic_block(function, "copy");
    let done = context.append_basic_block(function, "done");
    builder.position_at_end(entry);
    let active = builder.build_load(flag_type, flag.as_pointer_value(), "active")?.into_int_value();
    builder.build_store(flag.as_pointer_value(), flag_type.const_zero())?;
    let pending = builder.build_int_compare(IntPredicate::NE, active, flag_type.const_zero(), "pending")?;
    let has_target = builder.build_is_not_null(target, "has_target")?;
    let copy_exception = builder.build_and(pending, has_target, "copy_exception")?;
    builder.build_conditional_branch(copy_exception, copy, done)?;

    // Copy the exception
    builder.position_at_end(copy);
    let size = slot_type.size_of().expect(INTERNAL_LLVM_ERROR);
    builder.build_memcpy(target, 1, slot.as_pointer_value(), 1, size)?;
    builder.build_unconditional_branch(done)?;

    builder.position_at_end(done);
    builder.build_return(Some(&builder.build_int_z_extend(pending, result_type, "result")?))?;
    Ok(())
}

/// Returns the block that leaves `function` with an exception. It is created empty on first use; the
/// POU generator adds the return at the end of the function.
pub fn exception_exit_block<'ink>(context: &'ink Context, function: FunctionValue<'ink>) -> BasicBlock<'ink> {
    find_exception_exit_block(function)
        .unwrap_or_else(|| context.append_basic_block(function, EXCEPTION_EXIT))
}

/// Marks the true branch of a conditional branch as unlikely, so LLVM lays out the code for the false one
pub fn mark_true_branch_unlikely<'ink>(context: &'ink Context, branch: InstructionValue<'ink>) {
    let weight_type = context.i32_type();
    let weights = context.metadata_node(&[
        context.metadata_string("branch_weights").into(),
        weight_type.const_int(UNLIKELY_WEIGHT, false).into(),
        weight_type.const_int(LIKELY_WEIGHT, false).into(),
    ]);
    branch.set_metadata(weights, context.get_kind_id("prof")).expect(INTERNAL_LLVM_ERROR);
}

pub fn find_exception_exit_block(function: FunctionValue<'_>) -> Option<BasicBlock<'_>> {
    function.get_basic_block_iter().find(|it| it.get_name().to_bytes() == EXCEPTION_EXIT.as_bytes())
}

fn define_task_local<'ink>(
    module: &Module<'ink>,
    index: &mut LlvmTypedIndex<'ink>,
    name: &str,
    data_type: BasicTypeEnum<'ink>,
) -> Result<GlobalValue<'ink>, CodegenError> {
    let global = module.add_global(data_type, None, name);
    global.set_initializer(&data_type.const_zero());
    global.set_linkage(Linkage::LinkOnceODR);
    global.set_visibility(GlobalVisibility::Default);
    global.set_thread_local_mode(Some(ThreadLocalMode::InitialExecTLSModel));
    index.associate_global(name, global)?;
    Ok(global)
}
