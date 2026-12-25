# Three of the checker's skipped tests fail, also upstream

46 of antt-elab's tests are marked `#[ignore]`. Found 2026-12-24 when they were run by hand. The same three fail on the initial release (`3237c1496`), built separately, with the same numbers. So our changes didn't cause them.

Run them with `lab/checker-tests/run TREE -p antt-elab --lib -- --ignored NAME...`, about 27 minutes for the three on a busy machine.

| Test | What it says | What we know |
|---|---|---|
| `build::every_group_of_the_ported_libraries_is_rebuilt_the_same` | `GeneralizedBooleanAlgebra.𝓓g: the builder refused it`: no number is left for a `mod _` block | A refusal, in a second way to build the tree that this test compares with the first |
| `print::the_prints_of_the_ported_libraries_read_back` | 12 of 303 files don't parse after they are printed, each at a qualified name, such as `pub Functor.id` | The printer or the parser is wrong about such names. Not a wrong proof by itself |
| `filled::every_third_edit_with_modules_that_are_opened_late` | 1 difference in 967 edits: `abbreviation-toggled` in `src/Base.antt`, "under the flag, over the record a run says or leaves" | The error messages differ, and not the verdict. See below |

`entry::records_timing` fails too when it has no files to measure. It is a measurement.

**The third one, judged by astra-rattle on both versions.** After we removed `abbrev` from `Path` and deleted every third checked file, both runs rejected the same declarations. The run that kept the earlier record explained four more errors in detail. A fresh check included all four explanations. We saw no wrong acceptance in this case. That says nothing in general about whether results can be reused safely.

Next: reduce the three to small files, and then fix them or report them upstream.
