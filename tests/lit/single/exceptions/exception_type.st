// RUN: %COMPILE %s && %RUN | %CHECK %s

// EXCEPTION is a struct that the compiler provides without a declaration

FUNCTION make_exception : EXCEPTION
VAR_INPUT
    code : DINT;
END_VAR
    make_exception.nCode := code;
    make_exception.sMessage := 'from a function';
END_FUNCTION

FUNCTION main : DINT
VAR
    empty : EXCEPTION;
    initialized : EXCEPTION := (nCode := 7, sMessage := 'initialized', nLine := 3);
    returned : EXCEPTION;
    copied : EXCEPTION;
END_VAR
    // CHECK: empty: 0 '' '' 0
    printf('empty: %d $'%s$' $'%s$' %u$N', empty.nCode, REF(empty.sMessage), REF(empty.sPouName), empty.nLine);

    // CHECK: initialized: 7 'initialized' 3
    printf('initialized: %d $'%s$' %u$N', initialized.nCode, REF(initialized.sMessage), initialized.nLine);

    returned := make_exception(42);
    // CHECK: returned: 42 'from a function'
    printf('returned: %d $'%s$'$N', returned.nCode, REF(returned.sMessage));

    copied := initialized;
    copied.sPouName := 'main';
    // CHECK: copied: 7 'initialized' 'main'
    printf('copied: %d $'%s$' $'%s$'$N', copied.nCode, REF(copied.sMessage), REF(copied.sPouName));

    main := 0;
END_FUNCTION
