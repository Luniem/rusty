# Control Flow

Five statements decide what runs: two that choose, and three that repeat. Three more end a pass, a loop, or a POU early, and two handle errors.


## IF

`IF` tests a condition and runs the block of the first test that is true:

```iecst
IF level > high THEN
    valve := Closed;
ELSIF level < low THEN
    valve := Open;
ELSE
    valve := Hold;
END_IF
```

`ELSIF` and `ELSE` are optional, and `ELSIF` can repeat. The condition is a `BOOL`; see [basic types](basic-types.md#bool) for what happens when you write a number.


## CASE

`CASE` chooses on one value. A branch can name one value, a list, or a range, and `ELSE` catches the rest:

```iecst
CASE step OF
    0:        motor := 0;
    1, 2:     motor := 50;
    3..6:     motor := 100;
ELSE
    motor := 0;
END_CASE
```

The value can be an integer or an enumeration, which is what makes `CASE` the natural shape for a state machine:

```iecst
TYPE State: (Idle, Running, Stopped);
END_TYPE

PROGRAM Machine
    VAR
        current: State;
        start, stop: BOOL;
    END_VAR

    CASE current OF
        Idle:    IF start THEN current := Running; END_IF
        Running: IF stop  THEN current := Stopped; END_IF
        Stopped: current := Idle;
    END_CASE
END_PROGRAM
```

Only the matching branch runs. There is no fall-through between branches.


## FOR

`IF` and `CASE` choose once. The next three statements repeat. `FOR` counts a variable from one value to another, and `BY` sets the step, which can be negative:

```iecst
FOR i := 1 TO 10 DO
    total := total + samples[i];
END_FOR

FOR i := 10 TO 1 BY -3 DO   (* 10, 7, 4, 1: four passes *)
    total := total + i;
END_FOR
```

The end value is included. The counter is an ordinary variable of the POU, and after the loop it keeps the value that ended it: after `FOR i := 1 TO 3`, `i` is `4`, and after `FOR i := 10 TO 1 BY -3`, `i` is `-2`. When the body never runs, the counter keeps the start value.


## WHILE and REPEAT

`FOR` needs the number of passes in advance. `WHILE` and `REPEAT` test a condition instead. `WHILE` tests before the body, so the body can run zero times. `REPEAT` tests after it, so the body always runs at least once. `UNTIL` states when to stop, and its condition takes no semicolon:

```iecst
WHILE remaining > 0 DO
    remaining := remaining - 1;
END_WHILE

REPEAT
    attempts := attempts + 1;
UNTIL attempts >= 3
END_REPEAT
```

A loop whose condition never becomes false never ends. There is no watchdog in the language.


## EXIT, CONTINUE and RETURN

`EXIT` leaves the loop, `CONTINUE` starts the next pass, and both act on the innermost loop only:

```iecst
FOR i := 1 TO 10 DO
    IF samples[i] = 0 THEN
        CONTINUE;
    END_IF
    IF samples[i] > limit THEN
        EXIT;
    END_IF
    total := total + samples[i];
END_FOR
```

`RETURN` leaves the POU at once. In a function, assign the result before you return:

```iecst
FUNCTION Divide: DINT
    VAR_INPUT
        a, b: DINT;
    END_VAR

    IF b = 0 THEN
        Divide := 0;
        RETURN;
    END_IF

    Divide := a / b;
END_FUNCTION
```


## TRY and THROW

`THROW` stops the normal flow with an exception, and `TRY` handles it. An exception is a value of the built-in struct `EXCEPTION`:

```iecst
TYPE EXCEPTION :
STRUCT
    nCode : DINT;
    sMessage : STRING[80];
    sPouName : STRING[64];
    nLine : UDINT;
END_STRUCT
END_TYPE
```

Set `nCode` and `sMessage` yourself. `THROW` writes the name of the POU and the line of the `THROW` into `sPouName` and `nLine`:

```iecst
PROGRAM Tank
    VAR
        level: DINT;
        error, caught: EXCEPTION;
        alarm, pump: BOOL;
        checks: DINT;
    END_VAR

    TRY
        IF level > 100 THEN
            error.nCode := 1;
            error.sMessage := 'tank full';
            THROW error;
        END_IF
        pump := TRUE;      (* skipped after the THROW *)
    CATCH (caught)
        alarm := TRUE;     (* caught.sPouName is 'Tank' *)
    FINALLY
        checks := checks + 1;   (* runs in all cases *)
    END_TRY
END_PROGRAM
```

`THROW` cuts a POU name of more than 64 characters, such as the qualified name of a method, to 64 characters.

Use codes of 0 or more. Negative codes are reserved for errors that the compiler and the runtime raise, so a handler can tell both kinds apart with `nCode < 0`. A literal or a constant below 0 that is assigned to `nCode` gets a warning (E171); a code that is only known at runtime is not checked.

An exception in the `TRY` clause skips the rest of it. `CATCH` copies the exception into the variable in parentheses and runs its block. The variable must be of type `EXCEPTION` and can be any target of an assignment, such as an array element. Leave out the parentheses if you do not need the exception. `FINALLY` runs after the `TRY` clause, after the `CATCH` clause, and also when an exception leaves the statement. A `TRY` needs at least one of `CATCH` and `FINALLY`.

An exception leaves a `TRY` statement when it has no `CATCH`, when the `CATCH` clause throws, or when the `FINALLY` clause throws, which replaces the pending exception. The enclosing `TRY` statement handles it next. Inside `CATCH`, `THROW;` without a value passes the caught exception on unchanged, with its original POU and line.

An exception outside of every `TRY` ends the POU at once, like `RETURN`, and continues in the calling POU as if the call had thrown it. The rest of the statement with the call does not run: after `x := f();`, `x` keeps its value, and a function block that throws does not copy its outputs (`=>`). This applies to functions, function blocks, methods, actions, and programs, and to calls through references and interfaces. A function declared `{external}` cannot throw.

An exception that no POU handles ends the program for the current cycle. The runtime that calls the program gets the exception and decides what happens next; see [The C Interface](../interop/c-interface.md#exceptions).

`RETURN`, `EXIT`, and `CONTINUE` cannot leave a `TRY` statement that has a `FINALLY` clause, from none of its clauses (E170), because the jump would skip `FINALLY` or discard a pending exception. A jump that stays inside the statement, such as `EXIT` of a loop in the `TRY` clause, is allowed. A `TRY` statement without `FINALLY` has no such rule.

When an exception ends a POU, its instances on the stack (`VAR_TEMP`, and the local variables of a function or method) run `FB_EXIT`, as at the end and on `RETURN`. `FB_EXIT` can call other POUs while the exception is pending. An exception in `FB_EXIT` replaces the pending one, and the instances that are not cleaned up yet do not run `FB_EXIT`.

`TRY`, `CATCH`, `FINALLY`, `END_TRY`, and `THROW` are keywords, so you cannot use them as names.


## What's next

The next chapter writes code that others can call: [functions](functions.md).
