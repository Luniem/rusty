FUNCTION check : DINT
VAR_INPUT
    code : DINT;
END_VAR
VAR
    error : EXCEPTION;
END_VAR
    IF code <> 0 THEN
        error.nCode := code;
        error.sMessage := 'check failed';
        THROW error;
    END_IF
END_FUNCTION

PROGRAM failing
VAR_INPUT
    code : DINT;
END_VAR
VAR_OUTPUT
    started : DINT;
    finished : DINT;
END_VAR
    started := started + 1;
    check(code);
    finished := finished + 1;
END_PROGRAM

PROGRAM working
VAR_OUTPUT
    started : DINT;
    finished : DINT;
END_VAR
    started := started + 1;
    check(0);
    finished := finished + 1;
END_PROGRAM
