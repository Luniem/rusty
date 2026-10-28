// RUN: %COMPILE %s && %RUN | %CHECK %s

// A call through a method table can reach an implementation that throws, so it is checked like a
// direct call

INTERFACE ISensor
METHOD read : DINT
END_METHOD
END_INTERFACE

FUNCTION_BLOCK base IMPLEMENTS ISensor
VAR
    error : EXCEPTION;
END_VAR
METHOD read : DINT
    read := 1;
END_METHOD
END_FUNCTION_BLOCK

FUNCTION_BLOCK broken EXTENDS base
METHOD read : DINT
    error.nCode := 2;
    THROW error;
END_METHOD
    error.nCode := 3;
    THROW error;
END_FUNCTION_BLOCK

FUNCTION main : DINT
VAR
    working : base;
    failing : broken;
    reference : REF_TO base;
    sensor : ISensor;
    caught : EXCEPTION;
    value : DINT;
END_VAR
    // CHECK: working: 1
    reference := REF(working);
    printf('working: %d$N', reference^.read());

    // CHECK: virtual method: 0 2
    reference := REF(failing);
    TRY
        value := reference^.read();
    CATCH (caught)
        printf('virtual method: %d %d$N', value, caught.nCode);
    END_TRY

    // CHECK: body through a pointer: 3
    TRY
        reference^();
    CATCH (caught)
        printf('body through a pointer: %d$N', caught.nCode);
    END_TRY

    // CHECK: interface method: 2
    sensor := failing;
    TRY
        value := sensor.read();
    CATCH (caught)
        printf('interface method: %d$N', caught.nCode);
    END_TRY

    main := 0;
END_FUNCTION
