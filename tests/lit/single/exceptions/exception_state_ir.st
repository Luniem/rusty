// RUN: %COMPILE_IR %s | %CHECK_IR %s

// The flag and the slot are thread-local, because each task runs on a thread of its own. The
// initial-exec model makes an access a fixed offset from the thread pointer, without allocation.

FUNCTION main : DINT
VAR
    error : EXCEPTION;
END_VAR
    TRY
        THROW error;
    CATCH
        main := 1;
    END_TRY
END_FUNCTION

// CHECK: @__exception_active = linkonce_odr thread_local(initialexec) global i8 0
// CHECK: @__exception = linkonce_odr thread_local(initialexec) global %EXCEPTION zeroinitializer

// The runtime takes an exception that leaves a program: read and clear the flag, copy the exception
// CHECK-LABEL: define weak_odr i32 @__exception_take(ptr %0)
// CHECK: %active = load i8, ptr @__exception_active
// CHECK-NEXT: store i8 0, ptr @__exception_active
// CHECK-NEXT: %pending = icmp ne i8 %active, 0
// CHECK-NEXT: %has_target = icmp ne ptr %0, null
// CHECK-NEXT: %copy_exception = and i1 %pending, %has_target
// CHECK-NEXT: br i1 %copy_exception, label %copy, label %done
// CHECK: copy:
// CHECK-NEXT: call void @llvm.memcpy.{{.*}}(ptr align 1 %0, ptr align 1 @__exception,
// CHECK: done:
// CHECK-NEXT: %result = zext i1 %pending to i32
// CHECK-NEXT: ret i32 %result

// CHECK-LABEL: define i32 @main()
// THROW copies the exception into the slot, writes POU and line, sets the flag and branches to CATCH
// CHECK: call void @llvm.memcpy.{{.*}}(ptr align 1 @__exception, ptr align 1 %error,
// CHECK: store {{(volatile )?}}[65 x i8] c"main\00{{.*}}", ptr getelementptr inbounds nuw (%EXCEPTION, ptr @__exception, i32 0, i32 2)
// CHECK: store {{(volatile )?}}i32 11, ptr getelementptr inbounds nuw (%EXCEPTION, ptr @__exception, i32 0, i32 3)
// CHECK: store {{(volatile )?}}i8 1, ptr @__exception_active
// CHECK: br label %catch

// CATCH takes the exception and clears the flag
// CHECK: catch:
// CHECK: call void @llvm.memcpy.{{.*}}(ptr align 1 %__caught_exception, ptr align 1 @__exception,
// CHECK: store {{(volatile )?}}i8 0, ptr @__exception_active
