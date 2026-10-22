FUNCTION helper : DINT
VAR
    error : EXCEPTION;
END_VAR
    TRY
        error.nCode := 2;
        THROW error;
    CATCH (error)
        helper := error.nCode;
    END_TRY
END_FUNCTION
