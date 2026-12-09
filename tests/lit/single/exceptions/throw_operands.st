// RUN: %COMPILE %s && %RUN | %CHECK %s

// THROW accepts any expression of type EXCEPTION, and CATCH any assignable variable of that type

TYPE Holder :
STRUCT
    last : EXCEPTION;
END_STRUCT
END_TYPE

FUNCTION make_exception : EXCEPTION
VAR_INPUT
    code : DINT;
END_VAR
    make_exception.nCode := code;
    make_exception.sMessage := 'made';
END_FUNCTION

FUNCTION main : DINT
VAR
    history : ARRAY[1..2] OF EXCEPTION;
    holder : Holder;
    source : EXCEPTION := (nCode := 3, sMessage := 'initialized');
    source_ref : REF_TO EXCEPTION;
END_VAR
    // CHECK: call result: 7 'made' 'main'
    TRY
        THROW make_exception(7);
    CATCH (history[2])
        printf('call result: %d $'%s$' $'%s$'$N', history[2].nCode, REF(history[2].sMessage), REF(history[2].sPouName));
    END_TRY

    // CHECK: dereferenced: 3 'initialized'
    source_ref := REF(source);
    TRY
        THROW source_ref^;
    CATCH (holder.last)
        printf('dereferenced: %d $'%s$'$N', holder.last.nCode, REF(holder.last.sMessage));
    END_TRY

    main := 0;
END_FUNCTION
