use plc_ast::provider::IdProvider;

use crate::{
    resolver::AstAnnotations,
    test_utils::tests::{annotate_with_ids, index_with_ids},
};

fn throwing_implementations(src: &str) -> Vec<String> {
    let id_provider = IdProvider::default();
    let (unit, mut index) = index_with_ids(src, id_provider.clone());
    let annotations = annotate_with_ids(&unit, &mut index, id_provider.clone());
    let annotations = AstAnnotations::new(annotations, id_provider.clone().next_id());
    unit.implementations.iter().map(|it| it.name.clone()).filter(|it| annotations.can_throw(it)).collect()
}

#[test]
fn an_implementation_with_a_throw_can_throw() {
    let throwing = throwing_implementations(
        "
        FUNCTION thrower : DINT
        VAR error : EXCEPTION; END_VAR
            THROW error;
        END_FUNCTION

        FUNCTION quiet : DINT
            quiet := 1;
        END_FUNCTION
        ",
    );

    assert_eq!(throwing, vec!["thrower"]);
}

#[test]
fn callers_of_a_throwing_implementation_can_throw() {
    let throwing = throwing_implementations(
        "
        FUNCTION thrower : DINT
        VAR error : EXCEPTION; END_VAR
            THROW error;
        END_FUNCTION

        FUNCTION_BLOCK fb
        METHOD run
            thrower();
        END_METHOD
        END_FUNCTION_BLOCK

        ACTIONS fb
        ACTION act
            run();
        END_ACTION
        END_ACTIONS

        PROGRAM main
        VAR instance : fb; END_VAR
            instance.act();
        END_PROGRAM

        FUNCTION unrelated : DINT
            unrelated := 1;
        END_FUNCTION
        ",
    );

    assert_eq!(throwing, vec!["thrower", "fb.run", "fb.act", "main"]);
}

#[test]
fn a_throw_that_a_catch_clause_takes_does_not_count() {
    let throwing = throwing_implementations(
        "
        FUNCTION thrower : DINT
        VAR error : EXCEPTION; END_VAR
            THROW error;
        END_FUNCTION

        FUNCTION handled : DINT
        VAR error : EXCEPTION; END_VAR
            TRY
                THROW error;
                thrower();
            CATCH
                handled := 1;
            END_TRY
        END_FUNCTION
        ",
    );

    assert_eq!(throwing, vec!["thrower"]);
}

#[test]
fn a_throw_in_catch_or_finally_or_without_catch_counts() {
    let throwing = throwing_implementations(
        "
        FUNCTION rethrows : DINT
        VAR error : EXCEPTION; END_VAR
            TRY
                THROW error;
            CATCH
                THROW;
            END_TRY
        END_FUNCTION

        FUNCTION throws_in_finally : DINT
        VAR error : EXCEPTION; END_VAR
            TRY
                throws_in_finally := 1;
            CATCH
                throws_in_finally := 2;
            FINALLY
                THROW error;
            END_TRY
        END_FUNCTION

        FUNCTION only_finally : DINT
        VAR error : EXCEPTION; END_VAR
            TRY
                THROW error;
            FINALLY
                only_finally := 1;
            END_TRY
        END_FUNCTION

        FUNCTION nested : DINT
        VAR error : EXCEPTION; END_VAR
            TRY
                nested := 1;
            CATCH
                TRY
                    THROW error;
                FINALLY
                    nested := 2;
                END_TRY
            END_TRY
        END_FUNCTION
        ",
    );

    assert_eq!(throwing, vec!["rethrows", "throws_in_finally", "only_finally", "nested"]);
}

#[test]
fn recursion_without_a_throw_cannot_throw() {
    let throwing = throwing_implementations(
        "
        FUNCTION even : BOOL
        VAR_INPUT n : DINT; END_VAR
            IF n > 0 THEN even := odd(n - 1); ELSE even := TRUE; END_IF
        END_FUNCTION

        FUNCTION odd : BOOL
        VAR_INPUT n : DINT; END_VAR
            IF n > 0 THEN odd := even(n - 1); END_IF
        END_FUNCTION
        ",
    );

    assert!(throwing.is_empty());
}

#[test]
fn recursion_with_a_throw_can_throw() {
    let throwing = throwing_implementations(
        "
        FUNCTION even : BOOL
        VAR_INPUT n : DINT; END_VAR
        VAR error : EXCEPTION; END_VAR
            IF n < 0 THEN THROW error; END_IF
            IF n > 0 THEN even := odd(n - 1); ELSE even := TRUE; END_IF
        END_FUNCTION

        FUNCTION odd : BOOL
        VAR_INPUT n : DINT; END_VAR
            IF n > 0 THEN odd := even(n - 1); END_IF
        END_FUNCTION
        ",
    );

    assert_eq!(throwing, vec!["even", "odd"]);
}

#[test]
fn external_functions_cannot_throw() {
    let throwing = throwing_implementations(
        "
        {external}
        FUNCTION from_c : DINT
        END_FUNCTION

        FUNCTION caller : DINT
            caller := from_c();
        END_FUNCTION
        ",
    );

    assert!(throwing.is_empty());
}
