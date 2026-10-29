// RUN: %COMPILE %s && %RUN | %CHECK %s

// When an exception ends a POU, the instances on its stack run FB_EXIT, as on RETURN and at the end

FUNCTION fail : DINT
VAR_INPUT
    code : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    IF code <> 0 THEN
        error.nCode := code;
        THROW error;
    END_IF
END_FUNCTION

FUNCTION_BLOCK resource
VAR_INPUT
    name : STRING;
    exit_code : DINT;
END_VAR
METHOD FB_EXIT
    printf('release %s$N', REF(name));
    // A call that can throw works while an exception is pending, because the exception is kept aside
    fail(exit_code);
END_METHOD
END_FUNCTION_BLOCK

FUNCTION work : DINT
VAR_INPUT
    mode : DINT;
    exit_code : DINT;
END_VAR
VAR
    first : resource;
    second : resource;
END_VAR
    first.name := 'first';
    second.name := 'second';
    second.exit_code := exit_code;
    IF mode = 1 THEN
        work := 1;
        RETURN;
    END_IF
    fail(mode);
    work := 2;
END_FUNCTION

FUNCTION recover : DINT
VAR
    handle : resource;
END_VAR
    handle.name := 'handle';
    TRY
        fail(3);
    CATCH
        recover := 3;
        RETURN;
    END_TRY
    recover := 0;
END_FUNCTION

FUNCTION_BLOCK machine
METHOD run
VAR
    tool : resource;
END_VAR
    tool.name := 'tool';
    fail(4);
END_METHOD
END_FUNCTION_BLOCK

PROGRAM prog
VAR_TEMP
    buffer : resource;
END_VAR
    buffer.name := 'buffer';
    fail(6);
END_PROGRAM

FUNCTION main : DINT
VAR
    caught : EXCEPTION;
    machine_instance : machine;
END_VAR
    // Each path releases each instance once, the second instance first
    // CHECK: release second
    // CHECK-NEXT: release first
    // CHECK-NEXT: end: 2
    printf('end: %d$N', work(0, 0));

    // CHECK-NEXT: release second
    // CHECK-NEXT: release first
    // CHECK-NEXT: return: 1
    printf('return: %d$N', work(1, 0));

    // CHECK-NEXT: release second
    // CHECK-NEXT: release first
    // CHECK-NEXT: exception: 5
    TRY
        work(5, 0);
    CATCH (caught)
        printf('exception: %d$N', caught.nCode);
    END_TRY

    // An exception in FB_EXIT replaces the pending exception, and the remaining calls are skipped,
    // as for any exception in FINALLY
    // CHECK-NEXT: release second
    // CHECK-NEXT: replaced: 9
    TRY
        work(5, 9);
    CATCH (caught)
        printf('replaced: %d$N', caught.nCode);
    END_TRY

    // CHECK-NEXT: release second
    // CHECK-NEXT: thrown at the end: 9
    TRY
        work(0, 9);
    CATCH (caught)
        printf('thrown at the end: %d$N', caught.nCode);
    END_TRY

    // A RETURN in a CATCH clause also releases the instances
    // CHECK-NEXT: release handle
    // CHECK-NEXT: return from catch: 3
    printf('return from catch: %d$N', recover());

    // CHECK-NEXT: release tool
    // CHECK-NEXT: method: 4
    TRY
        machine_instance.run();
    CATCH (caught)
        printf('method: %d$N', caught.nCode);
    END_TRY

    // CHECK-NEXT: release buffer
    // CHECK-NEXT: program: 6
    TRY
        prog();
    CATCH (caught)
        printf('program: %d$N', caught.nCode);
    END_TRY

    main := 0;
END_FUNCTION
