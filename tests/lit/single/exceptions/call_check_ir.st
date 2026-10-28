// RUN: %COMPILE_IR %s | %CHECK_IR %s

// Only a call of a POU that can throw is followed by a check of the flag. A POU can throw if it
// contains a THROW or calls a POU that can throw.

FUNCTION thrower : DINT
VAR
    error : EXCEPTION;
END_VAR
    THROW error;
END_FUNCTION

FUNCTION forwarder : DINT
    forwarder := thrower();
END_FUNCTION

FUNCTION quiet : DINT
    quiet := 1;
END_FUNCTION

FUNCTION main : DINT
    main := quiet() + forwarder();
END_FUNCTION

// CHECK: @__exception_active = linkonce_odr thread_local(initialexec) global i8 0

// The forwarder passes the exception on: after the call it leaves through its exception exit
// CHECK-LABEL: define i32 @forwarder()
// CHECK: %call = call i32 @thrower()
// CHECK-NEXT: %exception_active = load i8, ptr @__exception_active
// CHECK-NEXT: %has_exception = icmp ne i8 %exception_active, 0
// CHECK-NEXT: br i1 %has_exception, label %exception.exit, label %call_continue
// CHECK: exception.exit:
// CHECK-NEXT: %forwarder_ret{{[0-9]*}} = load i32, ptr %forwarder
// CHECK-NEXT: ret i32 %forwarder_ret

// A function that cannot throw is called without a check
// CHECK-LABEL: define i32 @main()
// CHECK: %call = call i32 @quiet()
// CHECK-NOT: @__exception_active
// CHECK: %call1 = call i32 @forwarder()
// CHECK-NEXT: %exception_active = load i8, ptr @__exception_active
