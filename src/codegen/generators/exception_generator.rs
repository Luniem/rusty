//! The state of exception propagation: a flag that is set while an exception propagates, and a
//! slot that holds the exception.
//!
//! Each task runs on a thread of its own, so both are thread-local. They use the initial-exec model:
//! an access is a fixed offset from the thread pointer and never allocates. Every module that uses
//! exceptions defines both with the same linkonce definition, so the linker keeps one copy.

use inkwell::{
    module::{Linkage, Module},
    values::GlobalValue,
    GlobalVisibility, ThreadLocalMode,
};

use crate::{
    codegen::{llvm_index::LlvmTypedIndex, CodegenError},
    typesystem::{BOOL_TYPE, EXCEPTION_TYPE},
};

pub const EXCEPTION_FLAG: &str = "__exception_active";
pub const EXCEPTION_SLOT: &str = "__exception";

/// Defines the flag and the slot in the given module and returns an index with both
pub fn generate_exception_state<'ink>(
    module: &Module<'ink>,
    types: &LlvmTypedIndex<'ink>,
) -> Result<LlvmTypedIndex<'ink>, CodegenError> {
    let mut index = LlvmTypedIndex::default();
    for (name, type_name) in [(EXCEPTION_FLAG, BOOL_TYPE), (EXCEPTION_SLOT, EXCEPTION_TYPE)] {
        let data_type = types.get_associated_type(type_name)?;
        let global = module.add_global(data_type, None, name);
        global.set_initializer(&data_type.const_zero());
        define_task_local(global);
        index.associate_global(name, global)?;
    }
    Ok(index)
}

fn define_task_local(global: GlobalValue) {
    global.set_linkage(Linkage::LinkOnceODR);
    global.set_visibility(GlobalVisibility::Default);
    global.set_thread_local_mode(Some(ThreadLocalMode::InitialExecTLSModel));
}
