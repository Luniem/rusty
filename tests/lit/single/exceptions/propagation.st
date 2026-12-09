// RUN: %COMPILE %s && %RUN | %CHECK %s

// An exception that leaves a POU continues at the call, as if the call had thrown it

FUNCTION fail : DINT
VAR_INPUT
    code : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    fail := 1;
    IF code <> 0 THEN
        error.nCode := code;
        THROW error;
    END_IF
END_FUNCTION

FUNCTION middle : DINT
VAR_INPUT
    code : DINT;
END_VAR
    middle := fail(code) + 10;
    printf('not reached$N');
END_FUNCTION

FUNCTION text : STRING
VAR_INPUT
    code : DINT;
END_VAR
    text := 'returned';
    fail(code);
END_FUNCTION

FUNCTION countdown : DINT
VAR_INPUT
    depth : DINT;
END_VAR
    IF depth = 0 THEN
        fail(depth + 3);
    END_IF
    countdown := countdown(depth - 1);
END_FUNCTION

FUNCTION_BLOCK worker
VAR_INPUT
    code : DINT;
END_VAR
VAR_OUTPUT
    result : DINT;
END_VAR
    result := 1;
    fail(code);
    result := 2;
END_FUNCTION_BLOCK

FUNCTION_BLOCK machine
VAR
    steps : DINT;
END_VAR
METHOD run : DINT
VAR_INPUT
    code : DINT;
END_VAR
    run := fail(code);
END_METHOD
END_FUNCTION_BLOCK

ACTIONS machine
ACTION step
    steps := steps + 1;
    fail(5);
END_ACTION
END_ACTIONS

PROGRAM prog
VAR_INPUT
    code : DINT;
END_VAR
    fail(code);
END_PROGRAM

FUNCTION main : DINT
VAR
    caught : EXCEPTION;
    value : DINT;
    result : STRING := 'initial';
    worker_instance : worker;
    machine_instance : machine;
    output : DINT;
END_VAR
    // CHECK: without exception: 11
    value := middle(0);
    printf('without exception: %d$N', value);

    // The rest of the expression and the assignment do not run
    // CHECK: through a function: 11 1 fail 15
    TRY
        value := middle(1) + middle(0);
    CATCH (caught)
        printf('through a function: %d %d %s %u$N', value, caught.nCode, REF(caught.sPouName), caught.nLine);
    END_TRY

    // CHECK: aggregate result: initial
    TRY
        result := text(2);
    CATCH
        printf('aggregate result: %s$N', REF(result));
    END_TRY

    // CHECK: recursion: 3
    TRY
        countdown(5);
    CATCH (caught)
        printf('recursion: %d$N', caught.nCode);
    END_TRY

    // The outputs of a function block are not copied
    // CHECK: function block: 0 1 4
    TRY
        worker_instance(code := 4, result => output);
    CATCH (caught)
        printf('function block: %d %d %d$N', output, worker_instance.result, caught.nCode);
    END_TRY

    // CHECK: method: 6
    TRY
        machine_instance.run(6);
    CATCH (caught)
        printf('method: %d$N', caught.nCode);
    END_TRY

    // CHECK: action: 5
    TRY
        machine_instance.step();
    CATCH (caught)
        printf('action: %d$N', caught.nCode);
    END_TRY

    // CHECK: program: 8
    TRY
        prog(code := 8);
    CATCH (caught)
        printf('program: %d$N', caught.nCode);
    END_TRY

    // CHECK: handled: 2
    value := fail(0) + 1;
    printf('handled: %d$N', value);

    main := 0;
END_FUNCTION
