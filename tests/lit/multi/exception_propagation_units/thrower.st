FUNCTION thrower : DINT
VAR_INPUT
    code : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    error.nCode := code;
    THROW error;
END_FUNCTION
