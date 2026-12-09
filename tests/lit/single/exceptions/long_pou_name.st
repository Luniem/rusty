// RUN: %COMPILE %s && %RUN | %CHECK %s

// THROW cuts a POU name of more than 64 characters to 64 characters

FUNCTION_BLOCK conveyor_belt_with_a_name_that_is_long_enough_to_be_cut
METHOD stop_the_belt_and_report
VAR error : EXCEPTION; END_VAR
    THROW error;
END_METHOD
END_FUNCTION_BLOCK

FUNCTION main : DINT
VAR
    belt : conveyor_belt_with_a_name_that_is_long_enough_to_be_cut;
    caught : EXCEPTION;
END_VAR
    TRY
        belt.stop_the_belt_and_report();
    CATCH (caught)
        // CHECK: conveyor_belt_with_a_name_that_is_long_enough_to_be_cut.stop_the|
        printf('%s|$N', REF(caught.sPouName));
    END_TRY
END_FUNCTION
