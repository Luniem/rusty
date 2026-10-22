// RUN: %COMPILE %s && %RUN | %CHECK %s

// A THROW outside of TRY leaves the POU at once, in every kind of POU

FUNCTION check : DINT
VAR_INPUT
    value : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    check := 1;
    IF value < 0 THEN
        THROW error;
    END_IF
    check := 2;
END_FUNCTION

FUNCTION text : STRING
VAR
    error : EXCEPTION;
END_VAR
    text := 'before';
    THROW error;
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
    result : STRING;
END_VAR
    // CHECK: function without throw: 2
    printf('function without throw: %d$N', check(1));

    // CHECK: function with throw: 1
    printf('function with throw: %d$N', check(-1));

    // CHECK: aggregate return: before
    result := text();
    printf('aggregate return: %s$N', REF(result));

    // CHECK: function block: 1
    counter_instance();
    printf('function block: %d$N', counter_instance.count);

    // CHECK: method: 1
    printf('method: %d$N', machine_instance.run());

    // CHECK: action: 1
    machine_instance.step();
    printf('action: %d$N', machine_instance.count);

    // CHECK: program: 1
    prog();
    printf('program: %d$N', prog.count);

    main := 0;
END_FUNCTION
