FUNCTION main : DINT
VAR
    caught : EXCEPTION;
    value : DINT;
END_VAR
    TRY
        value := middle();
    CATCH (caught)
        printf('caught: %d %s %d$N', caught.nCode, REF(caught.sPouName), value);
    END_TRY
END_FUNCTION
