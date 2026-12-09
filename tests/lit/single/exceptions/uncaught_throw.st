// RUN: %COMPILE %s && %RUN | %CHECK %s

// A THROW outside of TRY leaves the POU at once, in every kind of POU

FUNCTION check : DINT
VAR_INPUT
    value : DINT;
END_VAR
VAR_IN_OUT
    steps : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    steps := 1;
    check := 1;
    IF value < 0 THEN
        THROW error;
    END_IF
    steps := 2;
    check := 2;
END_FUNCTION

FUNCTION text : STRING
VAR_IN_OUT
    steps : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    steps := 1;
    text := 'before';
    THROW error;
    steps := 2;
    text := 'after';
END_FUNCTION

FUNCTION_BLOCK counter
VAR_OUTPUT
    count : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    count := count + 1;
    THROW error;
    count := count + 100;
END_FUNCTION_BLOCK

FUNCTION_BLOCK machine
VAR_OUTPUT
    count : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
METHOD run : DINT
    run := 1;
    THROW error;
    run := 2;
END_METHOD
END_FUNCTION_BLOCK

ACTIONS machine
ACTION step
    count := count + 1;
    THROW error;
    count := count + 100;
END_ACTION
END_ACTIONS

PROGRAM prog
VAR_OUTPUT
    count : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    count := count + 1;
    THROW error;
    count := count + 100;
END_PROGRAM

FUNCTION main : DINT
VAR
    counter_instance : counter;
    machine_instance : machine;
    result : STRING := 'unchanged';
    value : DINT;
    steps : DINT;
END_VAR
    // The caller catches each exception, so it can show how far the POU got

    // CHECK: function without throw: 2 2
    value := check(1, steps);
    printf('function without throw: %d %d$N', steps, value);

    // The caller does not assign the result of a call that throws
    // CHECK: function with throw: 1 0
    value := 0;
    TRY
        value := check(-1, steps);
    CATCH
        printf('function with throw: %d %d$N', steps, value);
    END_TRY

    // CHECK: aggregate return: 1 unchanged
    TRY
        result := text(steps);
    CATCH
        printf('aggregate return: %d %s$N', steps, REF(result));
    END_TRY

    // CHECK: function block: 1
    TRY
        counter_instance();
    CATCH
        printf('function block: %d$N', counter_instance.count);
    END_TRY

    // CHECK: method: 0
    value := 0;
    TRY
        value := machine_instance.run();
    CATCH
        printf('method: %d$N', value);
    END_TRY

    // CHECK: action: 1
    TRY
        machine_instance.step();
    CATCH
        printf('action: %d$N', machine_instance.count);
    END_TRY

    // CHECK: program: 1
    TRY
        prog();
    CATCH
        printf('program: %d$N', prog.count);
    END_TRY

    main := 0;
END_FUNCTION
