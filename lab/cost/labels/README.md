# Following a run

An event records a statement, a loop turn, entry into a function or
departure from it. The event at a statement includes the locals just
before it runs. This lets a price depend on the size of a value.

[Meaning.antt](../../../rattle/logic/statements/src/Budget/Labels/Meaning.antt) defines the labels. To decide whether
these are the events you want to count, read `do_body`, `turning` and
`do_call`. Several events can occur between two steps of the interpreter.

The proof starts from the interpreter's own sequence of steps.
[Runs.antt](../../../rattle/logic/statements/src/Budget/Labels/Runs.antt) gives that sequence a log for each thread.
The result of `carries_all` has two parts, a final state with logs
and a proof that removing the logs gives the given final state.
`carries_exact` follows the same sequence one step at a time. It
records which thread ran, which log changed and how. This includes a
sequence that stops before the program has returned.

The labels are a definition. The proof shows that they can be carried
along a run. It assigns no prices and puts no limit on the run.

With this project's AnTT on PATH, run `bash lab/cost/check` from the repository root.
