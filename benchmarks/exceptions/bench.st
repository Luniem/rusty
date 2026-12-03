// Workloads for the runtime overhead of exceptions. Each chain recurses `depth` times before the
// leaf computes a value, so every level is a real call that the optimizer cannot inline away.
// The leaf fails if `x` is negative: with an exception, with a status code, or not at all.

// Without exceptions: the baseline
FUNCTION leaf_plain : DINT
VAR_INPUT x : DINT; END_VAR
    leaf_plain := x * 3 + 1;
END_FUNCTION

FUNCTION chain_plain : DINT
VAR_INPUT depth, x : DINT; END_VAR
    IF depth <= 0 THEN
        chain_plain := leaf_plain(x);
    ELSE
        chain_plain := chain_plain(depth - 1, x) * 5 + depth;
    END_IF
END_FUNCTION

// With an exception: every call is followed by a check of the flag
FUNCTION leaf_throw : DINT
VAR_INPUT x : DINT; END_VAR
VAR error : EXCEPTION; END_VAR
    IF x < 0 THEN
        error.nCode := x;
        THROW error;
    END_IF
    leaf_throw := x * 3 + 1;
END_FUNCTION

FUNCTION chain_throw : DINT
VAR_INPUT depth, x : DINT; END_VAR
    IF depth <= 0 THEN
        chain_throw := leaf_throw(x);
    ELSE
        chain_throw := chain_throw(depth - 1, x) * 5 + depth;
    END_IF
END_FUNCTION

// With a status code that each level checks by hand, as ST code does today
FUNCTION leaf_status : DINT
VAR_INPUT x : DINT; END_VAR
VAR_IN_OUT status : DINT; END_VAR
    IF x < 0 THEN
        status := x;
        RETURN;
    END_IF
    leaf_status := x * 3 + 1;
END_FUNCTION

FUNCTION chain_status : DINT
VAR_INPUT depth, x : DINT; END_VAR
VAR_IN_OUT status : DINT; END_VAR
VAR result : DINT; END_VAR
    IF depth <= 0 THEN
        chain_status := leaf_status(x, status);
    ELSE
        result := chain_status(depth - 1, x, status);
        IF status <> 0 THEN
            RETURN;
        END_IF
        chain_status := result * 5 + depth;
    END_IF
END_FUNCTION

// Entry points that handle the failure, so that the throw path can be measured end to end
FUNCTION catch_throw : DINT
VAR_INPUT depth, x : DINT; END_VAR
VAR caught : EXCEPTION; END_VAR
    TRY
        catch_throw := chain_throw(depth, x);
    CATCH (caught)
        catch_throw := caught.nCode;
    END_TRY
END_FUNCTION

FUNCTION catch_status : DINT
VAR_INPUT depth, x : DINT; END_VAR
VAR status : DINT; END_VAR
    catch_status := chain_status(depth, x, status);
    IF status <> 0 THEN
        catch_status := status;
    END_IF
END_FUNCTION

// The cost of entering a TRY statement whose clauses do not run
FUNCTION try_none : DINT
VAR_INPUT x : DINT; END_VAR
    try_none := leaf_throw(x);
END_FUNCTION

FUNCTION try_catch : DINT
VAR_INPUT x : DINT; END_VAR
    TRY
        try_catch := leaf_throw(x);
    CATCH
        try_catch := -1;
    END_TRY
END_FUNCTION

FUNCTION try_finally : DINT
VAR_INPUT x : DINT; END_VAR
VAR cleanups : DINT; END_VAR
    TRY
        try_finally := leaf_throw(x);
    FINALLY
        cleanups := cleanups + 1;
    END_TRY
END_FUNCTION
