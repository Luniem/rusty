// RUN: %COMPILE %s && %RUN | %CHECK %s

// A call can throw in every place where an expression can be: in a condition, in a loop bound, in an
// argument, or after a short-circuit operator

FUNCTION verified : BOOL
VAR_INPUT
    code : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    verified := TRUE;
    IF code <> 0 THEN
        error.nCode := code;
        THROW error;
    END_IF
END_FUNCTION

FUNCTION loop_end : DINT
VAR_INPUT
    code : DINT;
END_VAR
    verified(code);
    loop_end := 3;
END_FUNCTION

FUNCTION sum_of : DINT
VAR_INPUT
    a, b : DINT;
END_VAR
    printf('not reached$N');
    sum_of := a + b;
END_FUNCTION

FUNCTION main : DINT
VAR
    caught : EXCEPTION;
    count : DINT;
    i : DINT;
    value : DINT;
END_VAR
    // CHECK: while condition: 2 1
    count := 0;
    TRY
        WHILE verified(BOOL_TO_DINT(count = 2)) DO
            count := count + 1;
        END_WHILE
    CATCH (caught)
        printf('while condition: %d %d$N', count, caught.nCode);
    END_TRY

    // CHECK: for bound: 0 2
    count := 0;
    TRY
        FOR i := 1 TO loop_end(2) DO
            count := count + 1;
        END_FOR
    CATCH (caught)
        printf('for bound: %d %d$N', count, caught.nCode);
    END_TRY

    // CHECK: if condition: 3
    TRY
        IF verified(3) THEN
            printf('not reached$N');
        END_IF
    CATCH (caught)
        printf('if condition: %d$N', caught.nCode);
    END_TRY

    // CHECK: argument: 0 4
    value := 0;
    TRY
        value := sum_of(loop_end(0), loop_end(4));
    CATCH (caught)
        printf('argument: %d %d$N', value, caught.nCode);
    END_TRY

    // The right operand of AND_THEN runs only if the left one is TRUE
    // CHECK: short circuit: 0
    // CHECK: short circuit: 5
    FOR i := 0 TO 1 DO
        TRY
            IF i = 1 AND_THEN verified(5) THEN
                printf('not reached$N');
            END_IF
            printf('short circuit: 0$N');
        CATCH (caught)
            printf('short circuit: %d$N', caught.nCode);
        END_TRY
    END_FOR

    // CHECK: case selector: 6
    TRY
        CASE loop_end(6) OF
            3: printf('not reached$N');
        END_CASE
    CATCH (caught)
        printf('case selector: %d$N', caught.nCode);
    END_TRY

    // CHECK: case selector with range: 7
    TRY
        CASE loop_end(7) OF
            1..5: printf('not reached$N');
        END_CASE
    CATCH (caught)
        printf('case selector with range: %d$N', caught.nCode);
    END_TRY

    // CHECK: mux selector: 8
    TRY
        value := MUX(loop_end(8), 10, 20);
    CATCH (caught)
        printf('mux selector: %d$N', caught.nCode);
    END_TRY

    main := 0;
END_FUNCTION
