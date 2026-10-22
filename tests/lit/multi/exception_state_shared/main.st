FUNCTION main : DINT
VAR
    error : EXCEPTION;
END_VAR
    TRY
        error.nCode := 1;
        THROW error;
    CATCH (error)
        printf('main: %d helper: %d$N', error.nCode, helper());
    END_TRY
END_FUNCTION
