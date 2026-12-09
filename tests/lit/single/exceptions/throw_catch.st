// RUN: %COMPILE %s && %RUN | %CHECK %s

// A THROW inside TRY skips the rest of TRY and runs CATCH with a copy of the exception

FUNCTION main : DINT
VAR
    error : EXCEPTION;
    caught : EXCEPTION;
    steps : DINT;
END_VAR
    // CHECK: no exception: 11
    TRY
        steps := 1;
    CATCH (caught)
        steps := steps + 100;
    END_TRY
    steps := steps + 10;
    printf('no exception: %d$N', steps);

    // CHECK: with exception: 111
    steps := 0;
    TRY
        steps := 1;
        error.nCode := 42;
        error.sMessage := 'out of range';
        THROW error;
        steps := steps + 1000;
    CATCH (caught)
        steps := steps + 100;
    END_TRY
    steps := steps + 10;
    printf('with exception: %d$N', steps);

    // The compiler fills in the POU name and the line of the THROW
    // CHECK: caught: 42 'out of range' 'main' 26
    printf('caught: %d $'%s$' $'%s$' %u$N', caught.nCode, REF(caught.sMessage), REF(caught.sPouName), caught.nLine);

    // CHECK: thrown value unchanged: '' 0
    printf('thrown value unchanged: $'%s$' %u$N', REF(error.sPouName), error.nLine);

    // CHECK: without catch variable: 101
    steps := 0;
    TRY
        steps := 1;
        THROW error;
    CATCH
        steps := steps + 100;
    END_TRY
    printf('without catch variable: %d$N', steps);

    main := 0;
END_FUNCTION
