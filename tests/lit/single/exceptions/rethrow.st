// RUN: %COMPILE %s && %RUN | %CHECK %s

// THROW without an expression passes the caught exception on unchanged, with its original location

FUNCTION main : DINT
VAR
    error : EXCEPTION;
    inner : EXCEPTION;
    outer : EXCEPTION;
END_VAR
    TRY
        TRY
            error.nCode := 5;
            THROW error;
        CATCH (inner)
            inner.nCode := 6;
            THROW;
        END_TRY
    CATCH (outer)
        // CHECK: rethrown: 5 'main' 14
        printf('rethrown: %d $'%s$' %u$N', outer.nCode, REF(outer.sPouName), outer.nLine);
    END_TRY

    // A rethrow in a nested CATCH passes on the exception of the innermost CATCH
    TRY
        TRY
            error.nCode := 1;
            THROW error;
        CATCH
            TRY
                error.nCode := 2;
                THROW error;
            CATCH
                THROW;
            END_TRY
        END_TRY
    CATCH (outer)
        // CHECK: innermost: 2 32
        printf('innermost: %d %u$N', outer.nCode, outer.nLine);
    END_TRY

    main := 0;
END_FUNCTION
