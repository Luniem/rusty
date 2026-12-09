use insta::assert_snapshot;

use crate::test_utils::tests::parse_and_validate_buffered;

#[test]
fn statements_in_all_parts_of_a_try_statement_are_validated() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
            TRY
                a := 1;
            CATCH (b)
                c := 2;
            FINALLY
                THROW e;
            END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E048]: Could not resolve reference to a
      ┌─ <internal>:4:17
      │
    4 │                 a := 1;
      │                 ^ Could not resolve reference to a

    error[E048]: Could not resolve reference to b
      ┌─ <internal>:5:20
      │
    5 │             CATCH (b)
      │                    ^ Could not resolve reference to b

    error[E048]: Could not resolve reference to c
      ┌─ <internal>:6:17
      │
    6 │                 c := 2;
      │                 ^ Could not resolve reference to c

    error[E048]: Could not resolve reference to e
      ┌─ <internal>:8:23
      │
    8 │                 THROW e;
      │                       ^ Could not resolve reference to e
    ");
}

#[test]
fn members_of_the_builtin_exception_type_resolve() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
        VAR
            ex : EXCEPTION;
            code : DINT;
        END_VAR
            ex.nCode := 1;
            ex.sMessage := 'message';
            ex.sPouName := 'main';
            ex.nLine := 4;
            code := ex.nUnknown;
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E048]: Could not resolve reference to nUnknown
       ┌─ <internal>:11:24
       │
    11 │             code := ex.nUnknown;
       │                        ^^^^^^^^ Could not resolve reference to nUnknown
    ");
}

#[test]
fn a_user_type_cannot_be_named_exception() {
    let diagnostics = parse_and_validate_buffered(
        "
        TYPE EXCEPTION : STRUCT a : INT; END_STRUCT END_TYPE
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E004]: EXCEPTION can not be used as a name because it is a built-in datatype
      ┌─ <internal>:2:14
      │
    2 │         TYPE EXCEPTION : STRUCT a : INT; END_STRUCT END_TYPE
      │              ^^^^^^^^^ EXCEPTION can not be used as a name because it is a built-in datatype

    error[E004]: EXCEPTION: Ambiguous datatype.
      ┌─ <internal>:2:14
      │
    2 │         TYPE EXCEPTION : STRUCT a : INT; END_STRUCT END_TYPE
      │              ^^^^^^^^^ EXCEPTION: Ambiguous datatype.
    ");
}

#[test]
fn try_without_catch_or_finally_is_an_error() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
        VAR
            x : DINT;
        END_VAR
            TRY
                x := 1;
            END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E167]: TRY requires a CATCH or a FINALLY clause
      ┌─ <internal>:8:13
      │
    8 │             END_TRY
      │             ^^^^^^^ TRY requires a CATCH or a FINALLY clause
    ");
}

#[test]
fn try_with_catch_or_finally_is_valid() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
        VAR
            x : DINT;
            ex : EXCEPTION;
        END_VAR
            TRY
                x := 1;
            CATCH
            END_TRY

            TRY
                x := 2;
            FINALLY
            END_TRY

            TRY
                x := 3;
            CATCH (ex)
                x := ex.nCode;
            FINALLY
                x := 4;
            END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @"");
}

#[test]
fn rethrow_outside_of_catch_is_an_error() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
            THROW;

            TRY
                THROW;
            FINALLY
                THROW;
            END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E168]: THROW without an exception is only allowed in a CATCH clause
      ┌─ <internal>:3:13
      │
    3 │             THROW;
      │             ^^^^^ THROW without an exception is only allowed in a CATCH clause

    error[E168]: THROW without an exception is only allowed in a CATCH clause
      ┌─ <internal>:6:17
      │
    6 │                 THROW;
      │                 ^^^^^ THROW without an exception is only allowed in a CATCH clause

    error[E168]: THROW without an exception is only allowed in a CATCH clause
      ┌─ <internal>:8:17
      │
    8 │                 THROW;
      │                 ^^^^^ THROW without an exception is only allowed in a CATCH clause
    ");
}

#[test]
fn rethrow_anywhere_inside_of_catch_is_valid() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
        VAR
            x : DINT;
        END_VAR
            TRY
                x := 1;
            CATCH
                THROW;
                IF x = 1 THEN
                    THROW;
                END_IF
                TRY
                    THROW;
                FINALLY
                    THROW;
                END_TRY
            END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @"");
}

#[test]
fn rethrow_in_a_catch_does_not_reach_into_a_called_action() {
    let diagnostics = parse_and_validate_buffered(
        "
        PROGRAM main
            TRY
                THROW;
            CATCH
                cleanup();
            END_TRY
        END_PROGRAM

        ACTIONS main
            ACTION cleanup
                THROW;
            END_ACTION
        END_ACTIONS
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E168]: THROW without an exception is only allowed in a CATCH clause
      ┌─ <internal>:4:17
      │
    4 │                 THROW;
      │                 ^^^^^ THROW without an exception is only allowed in a CATCH clause

    error[E168]: THROW without an exception is only allowed in a CATCH clause
       ┌─ <internal>:12:17
       │
    12 │                 THROW;
       │                 ^^^^^ THROW without an exception is only allowed in a CATCH clause
    ");
}

#[test]
fn thrown_values_must_be_of_type_exception() {
    let diagnostics = parse_and_validate_buffered(
        "
        TYPE AliasedException : EXCEPTION; END_TYPE

        FUNCTION make : EXCEPTION
        END_FUNCTION

        PROGRAM main
        VAR
            ex : EXCEPTION;
            aliased : AliasedException;
            reference : REFERENCE TO EXCEPTION;
            code : DINT;
            message : STRING;
        END_VAR
            THROW ex;
            THROW aliased;
            THROW reference;
            THROW make();
            THROW code;
            THROW message;
            THROW 1001;
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E169]: Expected a value of type EXCEPTION, found DINT
       ┌─ <internal>:19:19
       │
    19 │             THROW code;
       │                   ^^^^ Expected a value of type EXCEPTION, found DINT

    error[E169]: Expected a value of type EXCEPTION, found STRING
       ┌─ <internal>:20:19
       │
    20 │             THROW message;
       │                   ^^^^^^^ Expected a value of type EXCEPTION, found STRING

    error[E169]: Expected a value of type EXCEPTION, found DINT
       ┌─ <internal>:21:19
       │
    21 │             THROW 1001;
       │                   ^^^^ Expected a value of type EXCEPTION, found DINT
    ");
}

#[test]
fn catch_variables_must_be_writable_exceptions() {
    let diagnostics = parse_and_validate_buffered(
        "
        TYPE AliasedException : EXCEPTION; END_TYPE
        TYPE Holder : STRUCT last : EXCEPTION; END_STRUCT END_TYPE

        PROGRAM main
        VAR
            ex : EXCEPTION;
            aliased : AliasedException;
            code : DINT;
            history : ARRAY[1..2] OF EXCEPTION;
            holder : Holder;
            target : REF_TO EXCEPTION;
        END_VAR
        VAR CONSTANT
            fixed : EXCEPTION;
        END_VAR
            TRY code := 1; CATCH (ex) END_TRY
            TRY code := 2; CATCH (aliased) END_TRY
            TRY code := 3; CATCH (code) END_TRY
            TRY code := 4; CATCH (fixed) END_TRY
            TRY code := 5; CATCH (EXCEPTION) END_TRY
            TRY code := 6; CATCH (history[2]) END_TRY
            TRY code := 7; CATCH (holder.last) END_TRY
            TRY code := 8; CATCH (target^) END_TRY
        END_PROGRAM
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E169]: Expected a value of type EXCEPTION, found DINT
       ┌─ <internal>:19:35
       │
    19 │             TRY code := 3; CATCH (code) END_TRY
       │                                   ^^^^ Expected a value of type EXCEPTION, found DINT

    error[E036]: Cannot assign to CONSTANT 'main.fixed'
       ┌─ <internal>:20:35
       │
    20 │             TRY code := 4; CATCH (fixed) END_TRY
       │                                   ^^^^^ Cannot assign to CONSTANT 'main.fixed'

    error[E050]: Expression EXCEPTION is not assignable.
       ┌─ <internal>:21:35
       │
    21 │             TRY code := 5; CATCH (EXCEPTION) END_TRY
       │                                   ^^^^^^^^^ Expression EXCEPTION is not assignable.
    ");
}

#[test]
fn jumps_cannot_leave_a_try_statement_with_finally() {
    let diagnostics = parse_and_validate_buffered(
        "
        FUNCTION main : DINT
        VAR i : DINT; END_VAR
            WHILE TRUE DO
                TRY
                    RETURN;
                CATCH
                    EXIT;
                FINALLY
                    CONTINUE;
                END_TRY
            END_WHILE
            TRY
                TRY
                    RETURN;
                CATCH
                    i := 1;
                END_TRY
            FINALLY
                IF i > 0 THEN
                    RETURN;
                END_IF
            END_TRY
        END_FUNCTION
        ",
    );

    assert_snapshot!(diagnostics, @r"
    error[E170]: RETURN cannot leave a TRY statement with a FINALLY clause
      ┌─ <internal>:6:21
      │
    6 │                     RETURN;
      │                     ^^^^^^ RETURN cannot leave a TRY statement with a FINALLY clause

    error[E170]: EXIT cannot leave a TRY statement with a FINALLY clause
      ┌─ <internal>:8:21
      │
    8 │                     EXIT;
      │                     ^^^^ EXIT cannot leave a TRY statement with a FINALLY clause

    error[E170]: CONTINUE cannot leave a TRY statement with a FINALLY clause
       ┌─ <internal>:10:21
       │
    10 │                     CONTINUE;
       │                     ^^^^^^^^ CONTINUE cannot leave a TRY statement with a FINALLY clause

    error[E170]: RETURN cannot leave a TRY statement with a FINALLY clause
       ┌─ <internal>:15:21
       │
    15 │                     RETURN;
       │                     ^^^^^^ RETURN cannot leave a TRY statement with a FINALLY clause

    error[E170]: RETURN cannot leave a TRY statement with a FINALLY clause
       ┌─ <internal>:21:21
       │
    21 │                     RETURN;
       │                     ^^^^^^ RETURN cannot leave a TRY statement with a FINALLY clause
    ");
}

#[test]
fn jumps_inside_a_try_statement_with_finally_are_valid() {
    let diagnostics = parse_and_validate_buffered(
        "
        FUNCTION main : DINT
        VAR i : DINT; END_VAR
            TRY
                FOR i := 1 TO 10 DO
                    IF i = 3 THEN CONTINUE; END_IF
                    IF i = 5 THEN EXIT; END_IF
                END_FOR
            CATCH
                WHILE i > 0 DO
                    i := i - 1;
                    EXIT;
                END_WHILE
            FINALLY
                REPEAT
                    EXIT;
                UNTIL TRUE END_REPEAT
            END_TRY

            // Without FINALLY, nothing is skipped
            WHILE TRUE DO
                TRY
                    EXIT;
                CATCH
                    RETURN;
                END_TRY
            END_WHILE
        END_FUNCTION
        ",
    );

    assert_snapshot!(diagnostics, @"");
}

#[test]
fn negative_exception_codes_are_reserved() {
    let diagnostics = parse_and_validate_buffered(
        "
        VAR_GLOBAL CONSTANT
            RESERVED : DINT := -3;
        END_VAR

        FUNCTION main : DINT
        VAR
            error : EXCEPTION := (nCode := -1);
            errors : ARRAY[0..1] OF EXCEPTION;
        END_VAR
            error.nCode := -2;
            errors[0].nCode := RESERVED;
            THROW error;
        END_FUNCTION
        ",
    );

    assert_snapshot!(diagnostics, @r"
    warning[E171]: Exception code -1 is reserved for compiler and runtime errors, use a code of 0 or more
      ┌─ <internal>:8:44
      │
    8 │             error : EXCEPTION := (nCode := -1);
      │                                            ^^ Exception code -1 is reserved for compiler and runtime errors, use a code of 0 or more

    warning[E171]: Exception code -2 is reserved for compiler and runtime errors, use a code of 0 or more
       ┌─ <internal>:11:28
       │
    11 │             error.nCode := -2;
       │                            ^^ Exception code -2 is reserved for compiler and runtime errors, use a code of 0 or more

    warning[E171]: Exception code -3 is reserved for compiler and runtime errors, use a code of 0 or more
       ┌─ <internal>:12:32
       │
    12 │             errors[0].nCode := RESERVED;
       │                                ^^^^^^^^ Exception code -3 is reserved for compiler and runtime errors, use a code of 0 or more
    ");
}

#[test]
fn exception_codes_of_zero_or_more_and_runtime_codes_are_valid() {
    let diagnostics = parse_and_validate_buffered(
        "
        FUNCTION main : DINT
        VAR_INPUT code : DINT; END_VAR
        VAR
            error : EXCEPTION := (nCode := 1);
            nCode : DINT;
        END_VAR
            error.nCode := 0;
            error.nCode := code;
            error.nCode := -code;
            nCode := -1;
            THROW error;
        END_FUNCTION
        ",
    );

    assert_snapshot!(diagnostics, @r"");
}
