// REQUIRES: system-linux

// The exception state is thread-local with the initial-exec model on every Linux target: each
// access is an offset from the thread pointer, with no call into a TLS runtime.

// RUN: %PLC -c -o %t.x86_64.o %s
// RUN: readelf -rW %t.x86_64.o | %CHECK_IR --check-prefix=X86_64 %s
// RUN: %PLC --target aarch64-linux-gnu -c -o %t.aarch64.o %s
// RUN: readelf -rW %t.aarch64.o | %CHECK_IR --check-prefix=AARCH64 %s
// RUN: %PLC --target armv7-linux-gnueabihf -c -o %t.armv7.o %s
// RUN: readelf -rW %t.armv7.o | %CHECK_IR --check-prefix=ARMV7 %s
// RUN: %PLC --target riscv64-linux-gnu -c -o %t.riscv64.o %s
// RUN: readelf -rW %t.riscv64.o | %CHECK_IR --check-prefix=RISCV64 %s

FUNCTION thrower : DINT
VAR_INPUT code : DINT; END_VAR
VAR error : EXCEPTION; END_VAR
    error.nCode := code;
    THROW error;
END_FUNCTION

FUNCTION forwarder : DINT
VAR_INPUT code : DINT; END_VAR
    forwarder := thrower(code) + 1;
END_FUNCTION

// X86_64-DAG: R_X86_64_GOTTPOFF {{.*}} __exception_active
// X86_64-DAG: R_X86_64_GOTTPOFF {{.*}} __exception

// AARCH64-DAG: R_AARCH64_TLSIE_ADR_GOTTPREL_PAGE21 {{.*}} __exception_active
// AARCH64-DAG: R_AARCH64_TLSIE_ADR_GOTTPREL_PAGE21 {{.*}} __exception

// ARMV7-DAG: R_ARM_TLS_IE32 {{.*}} __exception_active
// ARMV7-DAG: R_ARM_TLS_IE32 {{.*}} __exception

// RISCV64-DAG: R_RISCV_TLS_GOT_HI20 {{.*}} __exception_active
// RISCV64-DAG: R_RISCV_TLS_GOT_HI20 {{.*}} __exception
