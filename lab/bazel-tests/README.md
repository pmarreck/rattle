# The compiler's own Bazel tests

Run `bazel query 'tests(//...)'` in `rattle/` to list the compiler and library tests. Most come from the original project. Run them separately from `../../test`.

| File | What it does |
|---|---|
| `triage.lua` | Groups the failures of a run by cause, also of steps that failed before a test could run: `luajit triage.lua BAZEL_LOG TESTLOGS_FOLDER` |
| `run-elsewhere` | Runs tests of programs on another machine over ssh, for programs that this processor can't run: `run-elsewhere HOST BAZEL_BIN RATTLE_FOLDER < TARGETS` |
| `triage-test` | Tests `triage.lua` on the small logs in `fixtures/` |

Some of the tests run programs that need AVX-512. On a processor without it they fail with status 132, and `triage.lua` says so.
