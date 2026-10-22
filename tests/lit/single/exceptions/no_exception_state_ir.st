// RUN: %COMPILE_IR %s | %CHECK_IR %s

// Code that neither throws nor catches gets no exception state

FUNCTION main : DINT
VAR
    error : EXCEPTION;
END_VAR
    error.nCode := 1;
    main := error.nCode;
END_FUNCTION

// CHECK: define i32 @main()
// CHECK-NOT: __exception
