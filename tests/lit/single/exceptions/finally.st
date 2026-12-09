// RUN: %COMPILE %s && %RUN | %CHECK %s

// FINALLY runs after TRY, after CATCH, and before an exception leaves the TRY statement

FUNCTION main : DINT
VAR
    error : EXCEPTION;
    caught : EXCEPTION;
    steps : DINT;
END_VAR
    // CHECK: after try: 1001
    TRY
        steps := 1;
    CATCH
        steps := steps + 100;
    FINALLY
        steps := steps + 1000;
    END_TRY
    printf('after try: %d$N', steps);

    // CHECK: after catch: 1101
    steps := 0;
    TRY
        steps := 1;
        THROW error;
    CATCH
        steps := steps + 100;
    FINALLY
        steps := steps + 1000;
    END_TRY
    printf('after catch: %d$N', steps);

    // CHECK: without catch: 10001 7
    steps := 0;
    TRY
        TRY
            steps := 1;
            error.nCode := 7;
            THROW error;
            steps := steps + 100;
        FINALLY
            steps := steps + 10000;
        END_TRY
        steps := steps + 100;
    CATCH (caught)
        printf('without catch: %d %d$N', steps, caught.nCode);
    END_TRY

    // CHECK: from catch: 11001 8
    steps := 0;
    TRY
        TRY
            steps := 1;
            THROW error;
        CATCH
            steps := steps + 1000;
            error.nCode := 8;
            THROW error;
        FINALLY
            steps := steps + 10000;
        END_TRY
    CATCH (caught)
        printf('from catch: %d %d$N', steps, caught.nCode);
    END_TRY

    // An exception in FINALLY replaces the exception that propagates
    // CHECK: from finally: 9
    TRY
        TRY
            error.nCode := 1;
            THROW error;
        FINALLY
            error.nCode := 9;
            THROW error;
        END_TRY
    CATCH (caught)
        printf('from finally: %d$N', caught.nCode);
    END_TRY

    main := 0;
END_FUNCTION
