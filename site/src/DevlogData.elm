module DevlogData exposing
    ( allDays
    , findDay
    , findProofLayer
    , latestDay
    )

{-| Ground-truth chronological Show-and-Tell devlog data and Proof Pyramid architecture specs.
-}

import Model exposing (DayEntry, ProofLayer, ProofLayerId(..))


allDays : List DayEntry
allDays =
    [ latestDay
    , dayNine
    , dayEight
    , daySeven
    , daySix
    , dayFive
    , dayFour
    , dayThree
    , dayTwo
    , dayOne
    ]


findDay : Int -> DayEntry
findDay num =
    allDays
        |> List.filter (\entry -> entry.dayNumber == num)
        |> List.head
        |> Maybe.withDefault latestDay


latestDay : DayEntry
latestDay =
    { dayNumber = 10
    , dateLabel = "2027-01-01"
    , headline = "What happens when the input is empty?"
    , intro = "Imagine a loop that reads one byte and writes three. Give it an empty input. It still has to check whether there’s a byte to read. Our first estimate set aside four bytes of traffic for that last check, enough for an entire trip through the loop."
    , highlights =
        [ { commit = "loop-exit"
          , badge = "Experiment"
          , title = "Pay for the exit"
          , summary = "For a loop that checks the index at the top, the proof follows the path taken when the index reaches the limit. The loop exits before the read."
          , proofDetail = "In the interpreter, comparing the index, choosing a branch and exiting take three steps together. The test moves no bytes. If the checker cannot prove that path, it keeps the larger allowance."
          , controlNote = "We tried allowing only two steps. The proof failed. We also changed the test from less than to less than or equal. The checker declined to apply the cheaper exit rule."
          }
        , { commit = "stack-peak"
          , badge = "Resource limits"
          , title = "When do five and eight add up to eight?"
          , summary = "A caller holds five bytes while a helper uses eight. Together they need thirteen. If the caller releases its five bytes first, eight suffice."
          , proofDetail = "A loop can borrow eight bytes a thousand times and still need only eight if it releases them on every turn. We count the most explicit stack storage in use at once on one thread. The heap, padding and native call frames are outside that count."
          , controlNote = "We changed the expected peak from thirteen to eight while the caller still held its five bytes. The proof failed."
          }
        , { commit = "countdown"
          , badge = "Experiment"
          , title = "What if one path skips the subtraction?"
          , summary = "Start a counter at 15. If every path back to the top takes one away, the loop can return to the top at most 15 times. A path that leaves the loop can skip the subtraction."
          , proofDetail = "The checker follows each branch and checks that nothing overwrites the smaller value before the next turn. So far we’ve applied this rule to just one loop, in zlib."
          , controlNote = "We added a way back that skips the subtraction. The checker refused the bound. It also refused a subtraction that can wrap from zero to a huge number."
          }
        , { commit = "shared-proof"
          , badge = "Linking"
          , title = "One proof for the table"
          , summary = "Each caller can point to the same proof that the proposed prices agree with the functions in the linked program."
          , proofDetail = "We used one experimental compiler and one proof library for zlib and PrintableBinary. Each program supplied its own table. The private experiment covers selected functions. The full decompressor still needs a bound."
          , controlNote = "Giving one program the other program's table made the proof fail. The released compiler does not automatically derive these limits for arbitrary programs."
          }
        , { commit = "assembly-costs"
          , badge = "Machine code"
          , title = "Which code will run?"
          , summary = "A function can have an ordinary body and an assembly version selected by the processor. Counting the steps of the ordinary body tells us nothing about the cost of the assembly."
          , proofDetail = "We checked the cost report for both processor settings. In each report the assembly function has no cost limit."
          , controlNote = "We also tried giving that function a cost directly and using it from a caller with a limit. The compiler rejected both attempts."
          }
        ]
    }


dayNine : DayEntry
dayNine =
    { dayNumber = 9
    , dateLabel = "2027-01-01"
    , headline = "Can the encoder afford one more read?"
    , intro = "Give PrintableBinary one space. The encoder reads one byte and writes three bytes for the visible space ␣. That uses all four bytes its contract allows. Reading the input again would leave the output unchanged and break the promise."
    , highlights =
        [ { commit = "linked-costs"
          , badge = "Resource limits"
          , title = "The proof catches the extra read"
          , summary = "AnTT checked the step and traffic limits of all 56 PrintableBinary functions that declare them. The link uses a sliced core with four unproved modules. No call from those functions reaches a body in those modules. That leaves open whether the proofs rely on their types or specifications."
          , proofDetail = "52 functions have zero traffic through cleanup. Two glyph functions read at most three bytes each. Two loops have limits that depend on the input length. An extra read on every turn takes the encoder from four bytes to five per input byte."
          , controlNote = "Both the compiler and the proof reject that change. The compiler checks the space limits. They remain unproved. The command-line entry point has no limit."
          }
        , { commit = "proof-scope"
          , badge = "What the numbers mean"
          , title = "A step measures work in the interpreter"
          , summary = "The count covers one call, including the helpers it calls. It gives no time limit or upper bound on processor instructions. A call can still fault or run out of stack."
          , proofDetail = "In a separate build without proofs, the previous and current compilers produced identical PrintableBinary executables, byte for byte."
          , controlNote = "The proof covers the linked intermediate code. It leaves the native executable unverified. The original zlib decompressor still has no proof of its full resource use."
          }
        , { commit = "metered-loops"
          , badge = "Experiment"
          , title = "How much does an empty loop cost?"
          , summary = "Even with no input, the encoder checks whether it has reached the end. A proof needs to pay for that check. So far we’ve written a separate limit and proof by hand for each loop. The experimental library in lab/cost aims to automate that work. It reads the compiled function body and works out a price for each trip through the loop, including calls to helpers."
          , proofDetail = "In a separate experiment we tried the same library on the encoder. It charged for an entire extra trip, including four bytes of traffic. That allowance is too generous to prove the encoder’s four-bytes-per-input-byte limit. The linked proof above accounts for the exit separately."
          , controlNote = "Remove the counter increment from the sample loop and the analysis declines to give a price. The new calculation runs separately from the released #![bounded] checker."
          }
        , { commit = "test-coverage"
          , badge = "Reproduction"
          , title = "What does ./test cover?"
          , summary = "On x86-64 Linux, ./test checks the linked report against the saved rows and verifies that the extra read fails."
          , proofDetail = "It also checks Elm formatting, runs the site tests and runs elm-review. The full compiler and library Bazel tests and the proof checker’s Rust workspace run separately."
          , controlNote = "Tests that need other hardware and fresh processor measurements also run separately. Replaying saved measurements checks the records we already have."
          }
        ]
    }


dayEight : DayEntry
dayEight =
    { dayNumber = 8
    , dateLabel = "2026-12-30"
    , headline = "Which Proofs Can You Skip?"
    , intro = "A function’s contract should tell you what the function promises. If it imports a helper buried in the proof, you have to chase down that helper to see what you’re getting. One test looks for these imports."
    , highlights =
        [ { commit = "original-zlib"
          , badge = "Resource limits"
          , title = "Does the zlib decompressor have a resource limit?"
          , summary = "No. The original zlib in rattle/examples/zlib already has proofs about which bytes it decodes. We still have to add limits on the work and memory it uses."
          , proofDetail = "We kept measuring a smaller program and letting its results guide the work. We removed it. We’ll track the functions the original decompressor calls."
          , controlNote = "Removing the example also removed seven tests that expected the compiler to refuse a change. We listed the missing cases in the cost proof plan."
          }
        , { commit = "lemma-imports"
          , badge = "Compiler tests"
          , title = "Why did the import test time out?"
          , summary = "We don’t know what the disk was doing when the test hit its ten-minute limit. A separate run opened files and directories 52,047 times. We changed the test to read one packed copy of the sources."
          , proofDetail = "We scanned a fresh copy that nobody had read yet. The scan passed in 1.96 seconds. Linux charged it about 48 MB of input. The machine was less busy than we wanted for this test. We still need to check it during the full suite."
          , controlNote = "The project test checked 20,757 files and rejected broken inputs. The separate Bazel test passed three times with cached results disabled. The full compiler and proof-checker suites are still pending."
          }
        , { commit = "fixture-name"
          , badge = "Cost checker tests"
          , title = "Where is the real zlib?"
          , summary = "The full implementation is in rattle/examples/zlib. We renamed our small set of cost tests to codec_cost_tests so you can tell them apart. This change adds no resource limits to the full library."
          , proofDetail = "We compared the linked reports before and after the rename. All 14 rows for the example kept the same costs. The PrintableBinary report matched byte for byte."
          , controlNote = "One test looked for the number 128 in an error. Five other lines mentioned it too. We tightened four checks and tried each on a different error to make sure it failed."
          }
        ]
    }


daySeven : DayEntry
daySeven =
    { dayNumber = 7
    , dateLabel = "2026-12-28"
    , headline = "Same Output, One Read Too Many"
    , intro = "A loop can do extra work without changing a single byte of its output. How would you catch the extra work before shipping? We tried reading the same byte twice in a copy of the PrintableBinary encoder."
    , highlights =
        [ { commit = "slice-costs"
          , badge = "Proofs"
          , title = "Where Did the Four Bytes Go?"
          , summary = "Give the encoder a space. It reads one byte and writes three to make the space visible as ␣. That uses all four bytes of traffic the function allows for this input. A second read would leave the output unchanged."
          , proofDetail = "The extra read breaks the proof. For each input byte, the encoder and decoder each allow up to four bytes of reads and writes. AnTT now proves these limits and the step limits for both loops in Rattle’s intermediate code."
          , controlNote = "We asked for a helper with a different body from the one in the library. The proof passed locally. Linking caught the mismatch. A separate test had lost track of three loop invariants after renaming a function. We fixed the test and reran it."
          }
        , { commit = "cost-report-v2"
          , badge = "Scope"
          , title = "What Does That Buy You?"
          , summary = "If you hand the encoder 1,000 bytes and room for 3,000 bytes of output, one call has a budget of 300,028 abstract steps and 4,000 bytes of traffic. You can check the budget before choosing which 1,000 bytes to send."
          , proofDetail = "In the x86-64 Linux model, AnTT proves 54 of 56 step limits for PrintableBinary. The two exceptions are decode_glyph and decode_glyph_slice. At the time, the separate example had proofs for 4 of its 13 step limits."
          , controlNote = "Traffic counts each read and write, even a failed attempt. It doesn’t tell you how much memory you need at once. We still rely on the compiler for every space count. Neither example limited main, and these steps give no bound on processor instructions or time."
          }
        , { commit = "f1ec82c8b"
          , badge = "Correction · December 29"
          , title = "Which license covers the new PrintableBinary proofs?"
          , summary = "We put the wrong license in 122 proof files on December 28. Their headers now say MIT, matching lab/codec/LICENSE. One file, Shape.antt, adapts an argument from Rattle’s core library and keeps its Apache 2.0 notice."
          , proofDetail = "We compared all 123 new proof files with the December 28 release. Only the 122 license lines changed."
          , controlNote = "We reran ./test and compared both cost reports byte for byte with the published copies."
          }
        ]
    }


daySix : DayEntry
daySix =
    { dayNumber = 6
    , dateLabel = "2026-12-27"
    , headline = "How Much Work Can One Call Do?"
    , intro = "Suppose a function promises to use at most 1,536 steps. Where did that number come from? For a function that encodes one byte and decodes it again, the compiler now supplies a proof that the work fits. You can also see where it still relies on the compiler’s own count."
    , highlights =
        [ { commit = "zlib-counters"
          , badge = "Experiment"
          , title = "Can a Decoder Spend Its Last Turn?"
          , summary = "One search in zlib starts at 15 and works down through possible code lengths. We gave a copy of the search 14 tokens and made it spend one each time through the loop. AnTT accepted the proof that the counter can pay every time. With 13, it refused."
          , proofDetail = "In a copy of Code::find, we added one fact about the counter to the loop invariant. The existing proof steps worked unchanged. For Table::fill we extended the proof. Its two loops share 300 tokens. AnTT refused the proof with 299."
          , controlNote = "We compared the full trees of possible operations for the two versions of find. The comparison still allows the copy to stop at a fault. We have yet to prove the limit for the original function or for zlib as a whole."
          }
        , { commit = "decoder-checks"
          , badge = "Plan"
          , title = "When Can the Decoder Skip a Check?"
          , summary = "A valid PrintableBinary symbol consumes one to three bytes. Once the decoder knows a symbol is valid, testing that it consumed at least one byte would repeat work the proof already did. But an empty input consumes zero bytes."
          , proofDetail = "The contract for decode_glyph_raw guarantees that range only on success. Our plan is to give the optimizer that fact alongside the code. We still need to prove the rewrite and measure what disappears from the machine code."
          , controlNote = "The decoder has no explicit range check there today. We’ll add one for the experiment, then move it before the validity test. The same fact can no longer justify removing it."
          }
        , { commit = "table-costs"
          , badge = "Correction"
          , title = "Which Four Table Lookups Have Step Proofs?"
          , summary = "Our small test program, then called codec_cost_tests, has four step proofs for length and distance lookups. Its README missed them. The original Rattle zlib is a separate program with its own proof of what it decodes."
          , proofDetail = "For example, the helper len_base promises at most 256 abstract steps. AnTT checked a proof of an upper bound of 44 for one call. The compressor and decompressors still rely on the compiler’s count."
          , controlNote = "Look for len_base and adler32 in the same report. The first has a proof for its step limit. The second had only the compiler’s check in this run."
          }
        , { commit = "cost-report"
          , badge = "Proofs"
          , title = "What Fits in 1,536 Steps?"
          , summary = "For one call to roundtrip_byte, AnTT proved an upper bound of 183 against a limit of 1,536. The proof adds up charges for events such as comparing two numbers or taking a branch. It takes a separate argument to bound the instructions your processor executes."
          , proofDetail = "In the December 27 run, AnTT proved 52 of 56 step limits in PrintableBinary and 4 of 13 in the cost checker tests. The compiler supplied the counts for loops, bytes and space. Neither example put a limit on main."
          , controlNote = "In that report, encode_byte had a proved step limit and encode_slice had a checked one. The next day we added a proof for the loop in encode_slice. A call may still fault or run out of resources."
          }
        , { commit = "loop-step"
          , badge = "Cost limits"
          , title = "The Missing Step in a Loop"
          , summary = "A loop can do exactly the right work and still cost more than we allowed. Our compiler forgot to count the step back to the top. One example has two loops, and the compiler plans for up to 77 turns in each. So 154 steps were missing from its budget."
          , proofDetail = "The corrected counts for the 77-byte example are 2,340 steps for run and 2,504 for main. The old limits were 2,186 and 2,350. The compiler checks these limits on its intermediate code. They do not tell you how many instructions a processor executes."
          , controlNote = "Lower either new limit by one and the compiler refuses the example. Another test checks the definition itself. Remove the return to the loop header from the event log and AnTT refuses the proof that the log records that step."
          }
        , { commit = "suite-dec27"
          , badge = "Testing"
          , title = "Why We Needed a Second Processor"
          , summary = "We ran all 4,468 compiler and library test targets separately from ./test. On the first machine 4,456 passed. The other 12 stopped at an instruction the processor could not execute."
          , proofDetail = "Those 12 tests passed on a second machine with AVX-512. We compared the test scripts, executables and expected outputs byte for byte. The same files ran on both machines."
          , controlNote = "We checked every local failure log against the list of tests that ran on the second machine. None of the 4,468 results came from Bazel’s test cache."
          }
        , { commit = "one-spelling"
          , badge = "PrintableBinary"
          , title = "Can Two Keys Open the Same File?"
          , summary = "Suppose you use the encoded text as a database key. If two keys decode to the same bytes, a lookup under one can miss a file stored under the other. We proved that every accepted text is the only spelling of its bytes."
          , proofDetail = "The proof covers arbitrary lists in the specification. The slice functions have size limits. On success, neither can turn a nonempty input into an empty output. The decoder also promises that encoding its output bytes gives back the exact input."
          , controlNote = "A is normally one byte, 41 in hex. We changed a copy of the decoder and its specification to accept C2 80 as well. The old round trips still worked. AnTT rejected the new proof at the branch for C2."
          }
        , { commit = "first-bad-glyph"
          , badge = "PrintableBinary"
          , title = "Where Did the File Break?"
          , summary = "A decoder reads five bytes and finds a cut-off character. How much can you keep? In C2 B7 41 E2 90, the first two bytes encode zero and the third means A. The last two start a character that needs a third byte. You can keep two bytes of output. The error starts at byte 3, counting from zero."
          , proofDetail = "The decoder now promises the exact input offset, every output byte before the error and the number of bytes written. The rest of your buffer stays untouched. The proof checks the part already decoded after each trip around the loop, even if the rest of the file is bad."
          , controlNote = "We changed a copy to return the output count as the error offset. The old proof accepted that change. Both 2 and 3 are inside the file. Only 3 points to the start of the broken character. The new proof rejected the change."
          }
        ]
    }


dayFive : DayEntry
dayFive =
    { dayNumber = 5
    , dateLabel = "2026-12-26"
    , headline = "A Backup That Loses a Byte, Three Libraries and a Closer Look at Contracts"
    , intro = "We put a small proof on the first page. You can follow one byte from the original file to the backup and back. The playground had four command buttons that looked like they did nothing. They selected a command and waited for you to click Run. Now each button runs its command on the text in the editor."
    , highlights =
        [ { commit = "backup"
          , badge = "Start here"
          , title = "A File That Comes Back One Byte Short"
          , summary = "The new first page shows a backup that loses a zero byte. Both versions pass the same test on a file without zeros. You can check the original, try the fix, and edit the proof in the playground."
          , proofDetail = "AnTT accepts a proof that the fixed model restores every finite file it saves. The model represents zero separately and lets the other byte values go beyond 255. The promise concerns files made by this model’s save function. A disk error or a damaged file is outside it."
          , controlNote = "The two programs differ in one line. The original skips zero bytes. AnTT rejects the claim about all files and the claim about the three bytes 01 00 02. The fix writes each zero twice, and restore turns the pair back into one zero."
          }
        , { commit = "playground"
          , badge = "Try it"
          , title = "Which Button Checks the Proof?"
          , summary = "Open the playground and click antt check. Then try antt report for JSON, antt print for the core language or antt fmt for a formatted copy. The result appears beside the controls. Select it to see the full output."
          , proofDetail = "We ran all four commands in Chromium with the browser build of AnTT. Only check gives a proof verdict. A formatter can succeed without checking any proofs."
          , controlNote = "Try the growing space example. Click antt check to see the rejection, then antt fmt to see the same source formatted. The editor keeps your original text."
          }
        , { commit = "libraries"
          , badge = "Examples"
          , title = "What Exactly Does a Library Promise?"
          , summary = "You can now build three libraries from Rishi Jindal’s contribution to rattlelang/rattle (#80). They compute SHA-256, handle JSON strings and work with version numbers. Each comes with proofs about its own definitions. Two readers compared those definitions with the standards by hand."
          , proofDetail = "The hash covers messages shorter than 2^61 bytes, and finish trusts the total length you give it. The JSON reader expects valid UTF-8 and passes raw bytes above 127 through unchecked. The version library uses 64-bit numbers. Where the standard gives two versions equal precedence, compare can still order them by build metadata."
          , controlNote = "In rattle/examples/sha256, change a digit of a constant in src/lib.rt and rebuild with proofs. The code now disagrees with its specification. That experiment checks the connection between the two. It can’t tell you whether the specification itself matches the standard."
          }
        , { commit = "macro_patterns"
          , badge = "Contracts"
          , title = "Where the 3 Went"
          , summary = "You pass 3 to a macro that promises a function will return that number. The function always returns 7. Inside the promise, a pattern unpacked a pair and gave the name of your argument to its first value, 7. That left the checker to prove that 7 equals 7."
          , proofDetail = "The compiler now rejects a macro argument used as a binding in a tuple or record pattern. An ordinary let can still hide the argument. Rishi Jindal contributed the pattern fix in rattlelang/rattle #100. We also brought in a fix for a comparison between two line comments that the compiler used to skip in a foreign function’s contract."
          , controlNote = "We tried the old compiler. With a plain promise it accepted 7 and refused 3. With the pair pattern it accepted 3 too. The regression test checks why the new compiler refuses the pattern."
          }
        , { commit = "stack_frames"
          , badge = "Stack"
          , title = "Which Calls Have to Fit Together?"
          , summary = "One function calls few and then many. The frame for few is gone by the time many starts. But the second call reserves an extra 16 bytes even though all four arguments travel in registers."
          , proofDetail = "AnTT proves that 400 bytes suffice in the model of these four functions, counting from just before the call to main. At 384 bytes, the modeled check for the fixed storage of many fails."
          , controlNote = "We compared the model with recorded x86-64 instructions. We still rely on the disassembler and on how we translate those instructions. We have yet to prove that the executable stays within the modeled limit."
          }
        , { commit = "checker_tests"
          , badge = "Testing"
          , title = "What Changed When We Ran the Whole Checker Suite?"
          , summary = "Our earlier count of 6,599 covered one package. Running the full Rust workspace exposed seven failing tests. We removed the need for Python in six and tested both layouts of a diagnostic whose advice moves when the file name grows by one byte."
          , proofDetail = "The new run on x86-64 Linux reported 9,815 passed, zero failed and 60 ignored. Four other test programs reported success separately. We ran lab/checker-tests/run on Linux with a short temporary path outside any AnTT project."
          , controlNote = "The same tests in another temporary folder had seven failures. Five picked up an enclosing AnTT project. One needed a file name with invalid UTF-8, which that file system refused. One socket path was too long. We used /tmp on a memory file system for the clean run."
          }
        , { commit = "cost_experiment"
          , badge = "Experiment"
          , title = "What Can the Caller Still Afford?"
          , summary = "A function has 100 steps left. Its helper uses 80. The caller has 20 left when it gets the answer. Forget to count what the caller does next and a program can go over budget."
          , proofDetail = "We tried a new proof on 52 of the 55 PrintableBinary functions that then had a step limit. For one that encodes and decodes a byte, AnTT accepted an upper bound of 183 abstract steps, including its helpers. The source allows 1,536. Neither number tells you how many CPU instructions run."
          , controlNote = "Ask the same rule for 182 and AnTT refuses the proof. That leaves open whether a tighter proof could work. The experiment supplies its own program table and starts each function on its own. The compiler still lets authors leave out this proof. With AnTT you can check the rule in lab/cost. To repeat the experiment in lab/cost/experiment you also need the built compiler."
          }
        , { commit = "test-counts"
          , badge = "Testing"
          , title = "Which Tests Does One Command Run?"
          , summary = "Our test guide still said six scripts from lab/separate ran under ./test on x86-64 Linux. A seventh joined them in 7f59c4d0d. It checks the PrintableBinary cost example."
          , proofDetail = "We also left an old count in the guide. That version has 4,468 Bazel test targets in rattle/. We run that suite separately."
          , controlNote = "To check both counts, read the list in lab/separate and run bazel query 'tests(//...)' from rattle/. A list of tests tells you what is available. You need the results to know what passed."
          }
        , { commit = "methods"
          , badge = "Compiler"
          , title = "Which Method Did You Mean?"
          , summary = "A method call on a reference to a reference could choose a different method from the one Rust chose for the same source. Rattle checked the method that actually ran. The surprise was which method it picked."
          , proofDetail = "We reproduced the difference on &&str. Rishi Jindal’s change in rattlelang/rattle #109 makes the compiler refuse some calls when it can’t rule out another method."
          , controlNote = "This can also turn down a valid program. We kept a test where Rust accepts a call involving a slice and our compiler refuses it. The survey in docs/plan_context/rattlelang_survey.md gives the details."
          }
        ]
    }


dayFour : DayEntry
dayFour =
    { dayNumber = 4
    , dateLabel = "2026-12-25"
    , headline = "Stack Limits and Two Fixes to the Proof Checker"
    , intro = "Our usual project checks and the compiler’s Bazel tests run separately. Running the Bazel suite and following up on the results led us to correct three mistakes we had published. We also learned of three gaps in the original release that another project, rattlelang/rattle, has fixed and our version still had that day. In one, a contract can say less than it seems to. We documented all three before bringing in the fixes."
    , highlights =
        [ { commit = "all_tests"
          , badge = "Testing"
          , title = "Why the Checker Refused Some Valid Programs"
          , summary = "Rattle comes with thousands of tests for its compiler and its libraries. Our own test command leaves out most of them, so we ran them separately. That run and the checks after it found three mistakes in what we had published. The first is about the stack, the memory for calls inside calls. The compiler has to stay within a fixed amount of it, so every function that calls itself needs a recorded limit. In our cost checker, 13 functions called themselves directly, and we had recorded no limits for them. We removed the direct self-calls from eight of those functions and recorded limits for the other five. The second is in the proof checker, which compares the parts of a build. Two steps could read the same declarations in a different order, and it then reported wrongly that something had changed. So it refused some valid programs. The third is in the same comparison. It printed each module as text and compared the texts. Two modules of Rattle's own libraries are too large to print, and for those it compared only the name and the number of items. It compares fingerprints of the contents now, which have no such limit. Before publication, two tests could not build because the compiler could not prove that cleaning up a new field met its promise about running out of memory. We tightened the cleanup contract for that field."
          , proofDetail = "This is testing, and not a proof. Bazel, the build tool, reported results for all 4,451 test targets. It reused 4,268 cached passes and ran 183 tests here. Of those, 171 passed, bringing the local total to 4,439. The other 12 stopped with an illegal instruction because this processor lacks AVX-512. All 12 passed on a machine with those instructions. ./test, our own test command, passed too. Using the limits that we recorded, the stack test estimates a peak of about 3.6 million bytes for the compiler's baseline build, the one with few optimizations. About 4.2 million are allowed. Nobody has proved the tool behind that test. The proof checker has tests of its own, and we ran those of its largest part, the elaborator: 6,599 passed and none failed. Of 46 more that are skipped by default, 43 passed when we ran them separately. The other three fail, and they also fail in the original release. Correction, later the same day: this entry first gave those numbers as all of the checker's own tests. The 6,599 passes and the 46 tests skipped by default were for AnTT's elaborator alone. We had not run the full checker suite on this version."
          , controlNote = "Part of the new limit is a rule for functions with a cost limit. In the compiler's own form of such a function, statements may nest 32 levels deep. Our tests check that 32 are accepted, and that 33 are refused with a message that says why. Deeper nesting alone needn't mean that anything is wrong with the function, but our compiler can't check its cost. Running all of these tests with our own test command is still ahead of us. Our plan incorrectly described the termination rule as a local change. We had already published it in 7876ba338. If a function with a cost limit contains a loop or calls itself directly, the checker requires the full #[total] promise. The function must finish without panicking for every input its contract allows. That promise doesn't cover running out of stack or memory. The plan also called our cost limits and our ARM64 and SIMD work proved. The compiler checks the limits, and we still need to prove its counting. The ARM64 and SIMD proofs cover models of the instructions that we wrote by hand."
          }
        ]
    }


dayThree : DayEntry
dayThree =
    { dayNumber = 3
    , dateLabel = "2026-12-24"
    , headline = "Corrections, hardware tests and cost limits for a sample program"
    , intro = "We audited this page and corrected it: several claims said more than our checks show. We also took a step toward four guarantees on a single source (lab/validator/conjunction/): one #![total] + #![bounded] Rattle source compiles to x86-64 AVX2, ARM64 NEON, and Apple M4 Max FEAT_SME2 binaries that are decoded inside AnTT and executed there on fixed inputs. We compared the instruction models with real processors, and repaired them. We checked cost limits on a small sample program and worked on the proof for PrintableBinary streams."
    , highlights =
        [ { commit = "core_prices"
          , badge = "Audit & Correction"
          , title = "Two Limits We Published Were Wrong. The Compiler's Price List Was Too Low"
          , summary = "A Rattle function can promise a limit on its work and on the space it needs. To check that, the compiler counts the steps, and the most space in use at once. For the smallest library functions, such as adding two numbers, it looks up a fixed price. The compiler never compared those prices with the functions themselves. We made it do that, and 187 were too low. So two limits that we published were too low, both in our 77-byte example. One function promised at most 256 bytes, and with revised prices the compiler counts 288. The other promised 512, and it counts 541. We corrected both. The limits of our zlib and PrintableBinary libraries and of the 64-byte example still pass with the revised prices."
          , proofDetail = "These limits are checked, not proved. The compiler now compares every price with the function's body, and refuses its own library if a price is too low. But the same compiler does both counts, so a mistake in its rules could still hide in both. Proving the counting is still ahead of us. The space is an abstract count of bytes, and not the memory that a real processor uses."
          , controlNote = "With the old price list, the new comparison refuses the library, and it found each of those 187 functions. In the 77-byte example, each of the six limits is now just what the compiler counts: lowered by one, it is refused. In the same update, a function with a limit that loops or calls itself has to come with a proof that it ends, because we had accepted some endless loops. We also fixed two known holes in the proof checker, with tests from the Open Rattle project."
          }
        , { commit = "one_test"
          , badge = "Testing"
          , title = "Six of Our Checks Weren't Part of the Main Test. Now They Are"
          , summary = "This project has one command, ./test, that should run everything before we publish. It didn't. Six checks had to be started by hand. Two of them were the proofs of PrintableBinary and the cost checker examples. If a change had broken one of those proofs, ./test would still have passed. On x86-64 Linux with AVX2, ./test now runs all six."
          , proofDetail = "This is testing, and it proves nothing new. More is still missing from ./test, such as the Bazel tests of the Rattle compiler and its libraries, which mostly come from the original project, and the proof checker's own tests. On ARM64 machines, ./test runs only a smaller set of checks."
          , controlNote = "A list now says which script runs each check. ./test stops at once if a file in our lab folder is named like a check and isn't on the list, or if the script that should run it doesn't mention it. We removed a line from the list, named the wrong script and commented out a check, and it noticed each time. It only reads names. It can't see whether a check really runs, and one with an unusual name could still slip past. A reviewing AI model found that the first version passed when it couldn't list the files at all."
          }
        , { commit = "pb3b_bytes"
          , badge = "PrintableBinary"
          , title = "A Wrong Byte Passed the Decoder's Proof and Self-Test. Now It Is Refused"
          , summary = "PrintableBinary writes any bytes as readable text and back. Until today, the contracts of our two buffer functions limited lengths and the position of an error, and never said which bytes to write. If the encoded input was a single valid byte, a changed decoder could write a zero instead, and the proof and the self-test still passed. Now the contracts name the bytes. For every input within the stated size, and with enough room for the output, the encoder writes exactly the specified text. The decoder accepts exactly what the specification accepts, and gives the specified bytes. Both leave the rest of the buffer alone."
          , proofDetail = "The proofs cover the Rattle source, for inputs below 1,000,000 bytes to encode and below 3,000,000 to decode. The specification agrees with all 256 entries of the published character map, and for lists of bytes of any length it is proved that decoding gives back what was encoded. This release has no command-line program, and the native self-test is a build without proofs. Cost limits are checked, and the counting is still trusted."
          , controlNote = "That version refused 13 changes. Six of them were programs that do the wrong thing, such as writing a zero as the third byte when the encoded input has four. Tests of all encoded inputs of up to three bytes don't notice that one. For four of those, a twin that differs only in having the right value passes a trial proof. That guards against a mistake we made first: two programs were refused, but not for what they did wrong."
          }
        , { commit = "silicon"
          , badge = "Real Processors"
          , title = "We Checked Our Processor Models Against Real Chips, and They Were Wrong"
          , summary = "Our binary checker runs programs in models of ARM64 and x86-64 that we wrote by hand. A reviewing AI model showed that it accepted ARM64 programs that lose values their caller still needs. So we measured. An Apple M4 Max and two AMD processors ran single instructions, and each of the 497 records became a theorem that compares selected effects of one instruction with one step of the model. The old x86-64 model disagreed with 29 of 138 records. It had accepted a program that exits with 90 on a real processor as one that gives 171. We fixed those mistakes, and the checker refuses that program now."
          , proofDetail = "The records cover 61 of the 62 ARM64 instruction forms that the decoder accepts, and all 46 for x86-64. They are single cases, so they don't prove the models right for every input. Intel processors weren't tested, and neither were most faults or other SME vector lengths. ARM64 programs for macOS now have to return with sp, x19 to x29 and d8 to d15 as they were."
          , controlNote = "On the M4 Max, nine copies of the 77-byte program with one or two instructions changed still returned the right answer, 171, while they lost values of their caller. A test of the answer passes all nine. The checker refuses each of them. The validator has 113 controls now, and all are refused."
          }
        , { commit = "mir_run"
          , badge = "Binary Checker"
          , title = "The Binary Checker Now Compares Each Binary With the Compiler's MIR"
          , summary = "The MIR now runs inside AnTT on Rattle's machine semantics, and the checker matches the ordered direct-call observations from main, including scalar arguments, results and pointed-to bytes at entry and return, and then the exit code. This holds for the fixed inputs that we chose, and it proves nothing about other inputs. For those, the emitters, assembler and linkers are still trusted."
          , proofDetail = "MirRun.antt finds a run of the decoded MIR and proves that RattleMachine allows that ending. It does not prove that no other ending is possible. Work.antt runs the binary once and holds it to the calls. Another AI model attacked earlier versions and broke three of them. In the first, a changed key altered 63 buffer bytes and the exit code stayed 73. In the second, a binary could exit before it did its work. In the third, main could return the wrong number while the start code exited with the right one. It also showed that our tests with other keys could run another function than the one main calls. Those cases are refused now."
          , controlNote = "The controls for MIR, binaries, cost claims and key lists are refused, each at the theorem that we named for it. They include each of the cases above."
          }
        , { commit = "corrections"
          , badge = "Audit & Correction"
          , title = "What This Page Got Wrong"
          , summary = "Audits by two AI models on December 24 found that this page claimed too much. A second review the same day read every page, image and document, and found more, which this entry's corrections include. Our binary checker decoded the compiler's MIR and then ignored it. Cost limits are checked and not proved, because the compiler's own counting is trusted, and that counting was too low for at least one 64-bit function. Some endless loops still got a cost limit. The zlib decompressors have no proof yet of what they decode, and one library function of the PrintableBinary codec, decode_glyph, opts out of cost limits."
          , proofDetail = "Nothing new is proved here. The entries below were corrected in place. The proof checker has open soundness holes too, and antt/docs/soundness-record.md lists them. We ran Open Rattle's regression tests for two of them against our copy. AnTT accepted two statements that are false as written (E302). It also failed a test for refusing a check when old parts can't be removed (C125)."
          , controlNote = "Our negative controls missed all of this. The entries above have the fix for the binary checker. The December 24 entry on the compiler's price list has the fixes for the counting, the endless loops and both soundness holes. Proving the cost counting is a commitment in our plan."
          }
        , { commit = "2515be00c"
          , badge = "Compiler Stage 1->5"
          , title = "Self-Hosted #![bounded] Frontend Upgrade: Guarded Variable-Stride Loops, &mut [T].len(), and Slice-Copy Callee Costs"
          , summary = "Upgraded rattle/compiler/proving/prover/src/bounded.rt and verified it through the full Stage 1->5 self-hosting fixed point (stage4 == stage5): added path-sensitive guarded variable-stride loop certification (Mode::Strict add/sub with non-aliased >= 1 guards and unsigned widening casts), &mut [T].len() reborrow tracking, and slice-param copy propagation into parametric callee cost clauses."
          , proofDetail = "bounded.sh tests positive and negative examples, including N40-N43. The new rules admit variable-stride decoders, mutable-slice lengths and helpers that take slices. A later audit found that some endless loops were still accepted when a labeled block exits early. Since then, a function with a limit and a loop has to come with a proof that it ends."
          , controlNote = "4 new MFIC negative controls (N40-N43) refuse unguarded variable-stride loops, wrapping variable-stride loops (wrapping_add(step)), Opus-style stall-branch loops (if k > 0 { k -= 1 } else { pos += 1 }), and lying cost mem_bytes { 0 } on &mut [u8].len() loops."
          }
        , { commit = "e8b6dae20"
          , badge = "Codex Vertical Conjunction"
          , title = "77-Byte Multi-Op Program + Real Linked Darwin MH_EXECUTE (39 Validator Controls)"
          , summary = "Extended the example to two operations and an odd length (lab/validator/conjunction_77/): one #![total] + #![bounded] Rattle source (non-vector-multiple 77B nonuniform buffer, nonzero-start XOR composed with nonzero-start ADD forcing vector loops + scalar/predicated tails on AVX2, NEON, and Apple SME2) compiles to two checked ELF executables and a Mach-O object. We also check a 50,096-byte Darwin executable that no script rebuilds. The executables are decoded inside AnTT and executed there on fixed inputs. The emitters, assembler and linkers are still trusted for all other inputs."
          , proofDetail = "conj77_six_profile_full_buffer_equivalence bundles two kinds of checks, in our instruction models. The whole runs exit with 171 and check at most 391 bytes of buffer traffic. Separate direct calls check 77 bytes and two guards for each of five key pairs under six profiles. The Darwin runs start warm. The image is checked for W^X across 5 segments, for LC_MAIN at the start of the text, and for bl targets in the text or the stub range, but not for the stub code. Apart from these theorems, the emitters report 10 of 10 bounds checks left out, and the replay script tests exit 171 of the x86-64 program, and of a Darwin one with --m4max. The Linux ARM64 program does not run on hardware."
          , controlNote = "39 validator controls covering MIR, binaries and cost claims in lab/validator/check (incl. Mach-O __DATA RWX initprot=7, LC_MAIN entryoff+4, SME2 add->eor/smstart->nop, AVX2 vpaddb->vpxor, scalar addq->xorq, NEON add->eor) + tight frontend N-1 steps=3589 and false exit=172 refusals."
          }
        , { commit = "a9942c1ca"
          , badge = "64B Baseline Conjunction"
          , title = "One Source, Checked at Several Stages That Are Not Yet Joined"
          , summary = "Built lab/validator/conjunction/: a single #![total] + #![bounded] Rattle program proving its result (ensures { result == 73 }), with checked resource limits on main (steps <= 1800, mem_bytes <= 260, space <= 512), compiling to three native binaries that give the expected exit code in AnTT's instruction models under all 6 hardware profiles, on fixed inputs."
          , proofDetail = "replay.sh --m4max runs the source proofs and two refused variants (mem_bytes=259 and exit 74), then the binary checker. It compares two ELF executables and a Mach-O object with the checked bytes. It runs the x86-64 ELF locally, links a fresh Darwin executable on the Mac, and tests both exits. Those runs are separate from the theorems."
          , controlNote = "The replay requires the variants with mem_bytes=259 and with the false postcondition result==74 to fail. lab/validator/ has mutation controls of its own."
          }
        , { commit = "b7330396b"
          , badge = "Silicon Micro-Oracle"
          , title = "Per-Instruction Hardware Silicon Micro-Oracle on Physical AMD x86-64 & Apple M4 Max FEAT_SME2"
          , summary = "Built lab/backend/isa-oracle/ (strictly outside pure Nix CI) executing the AVX2 encodings and one scalar byte-XOR sequence on physical x86-64 and all 28 exact .inst 32-bit NEON + Apple M4 Max FEAT_SME2 encodings from A64Decode.antt/Simd.antt on physical Apple M4 Max silicon."
          , proofDetail = "Validates bit-for-bit output against scalar reference across 6 nonuniform edge-case keys, partial whilelo streaming predicates (lengths 17 and 63), and untouched guard bytes before/after active slices."
          , controlNote = "Three mutations have to fail on physical CPUs: AVX2 vpxor->vpor, NEON eor->orr and SME2 eor->orr."
          }
        , { commit = "0d5043ecf"
          , badge = "6-Profile Binary Validator"
          , title = "AnTT Binary Checker on Fixed Inputs: x86-64 AVX2, ARM64 NEON and Apple M4 Max SME2"
          , summary = "Built lab/validator/. At that milestone the checker parsed MIR headers and application crates and executed five compiled artifacts on fixed inputs (buf_xor.elf, slice_vertical.elf, simd_neon.elf, the Darwin object simd_sme2.o, and simd_x64.elf). An audit later found that the decoded MIR was never compared with the binary. The Binary Checker entry describes the fix."
          , proofDetail = "six_profile_cross_arch_binary_equivalence bundles six modeled runs. All return 73. Five check exactly 194 bytes of buffer traffic, and Linux NEON checks at most 196. Separate direct worker tests use eight keys. The Darwin runs start warm. Instruction limits: x86-64 AVX2 (<= 381 insts, cpuid/xgetbv, vzeroupper), x86-64 Scalar (<= 806 insts), ARM64 Linux NEON (<= 285 insts), Apple M4 Max FEAT_SME2 (svl=64, <= 182 insts, smstart/smstop), Short-SVL fallback (svl=32 -> NEON), and Darwin NEON."
          , controlNote = "32 mutations of binaries, limits and one MIR byte were refused at named theorems (including x64_vpxor_to_nop, x64_vzeroupper_to_nop, sme2_smstart_to_nop, sme2_smstop_to_nop, sme2_whilelo_to_nop, sme2_short_svl_uses_neon, neon_alu_to_nop, bitflip_text, byteflip_mir, x18, exec_gnu_stack, and N-1 limits for the one scalar program). The instruction limits of the SIMD programs were tested only well below the true value + bit-for-bit verify-bytes.sh on all 5 binaries."
          }
        , { commit = "3e9f35374"
          , badge = "Cost checker tests"
          , title = "What does the cost checker test?"
          , summary = "We checked limits on 13 functions in a small test program, then called codec_cost_tests. It covers two checksums, a header check, stored blocks and a single block with fixed Huffman codes. The full zlib implementation lives in rattle/examples/zlib."
          , proofDetail = "Under their preconditions, the checksum functions and the header check (without a preset dictionary) agree with the definitions in specs/Lib.antt. The library functions have termination proofs and checked abstract limits. For the compressor and the decompressors, the contracts give lengths only, and none says which bytes come out. The decompressor for fixed Huffman codes takes one final block, with a stream length and max_out below 100000. It is tested on real libz.so-compressed streams (Wikipedia, Hello Rattle LZ77 30B->23B, and 20x A RLE 20B->11B) plus 20B->10B zip-bomb overflow rejection."
          , controlNote = "The checker refused all seven changes in the test script. We changed the Adler-32 modulus and the CRC-32 polynomial, added recursion and set four limits too low. The last version of that script is in commit 2c171a518750."
          }
        , { commit = "3d5baa772"
          , badge = "Stream Induction + Bounded"
          , title = "pb3b Prefix-Free Arbitrary-Length Stream Induction + #![bounded] Limits (encode_slice & decode_slice)"
          , summary = "Upgraded lab/codec/printable_binary/ (pb3b) from single-byte proofs to theorems about byte lists of any length. At that point, every library function except decode_glyph had a checked cost limit, including encode_slice and decode_slice."
          , proofDetail = "The list round-trip and injectivity proofs (roundtrip_list, encode_list_injective) cover the AnTT specification on byte lists, and decode_one_prefix covers any byte before any rest. Five rejection theorems are individual examples. At that point the Rattle slice functions had length postconditions and checked costs: encode_slice (512 B of space, 300*len+28 steps, 4*len mem_bytes) and decode_slice (784 B, 1110*len+75 steps, 4*len mem_bytes)."
          , controlNote = "The check then had six negative controls (lab/codec/printable_binary/check.sh): spec corruption, O(1)->O(n) recursion under cost space { 512 } (AnTT counterexample 600 <= 512 at rem = 1), plus O(1) steps and 0 mem_bytes lies on BOTH encode_slice and decode_slice."
          }
        ]
    }


dayTwo : DayEntry
dayTwo =
    { dayNumber = 2
    , dateLabel = "2026-12-23"
    , headline = "Day 2 — MIR/SingleFrame Refinement, Lean 4.33.1 Models & a Faster Bootstrap"
    , intro = "We put the fork under adversarial pressure: connected a small hand-written language to our memory model, and that to models of x86-64 and ARM64, dogfooded a 256-byte PrintableBinary codec (and committed its replay crate), added pure-Nix Lean 4.33.1 wasm32 and AArch64 reference models, and made the bootstrap use more cores."
    , highlights =
        [ { commit = "a9c1f59f5"
          , badge = "Model Proofs"
          , title = "MirToMem + Unified Single-Frame Flat ByteMem Proofs (x86-64 & ARM64)"
          , summary = "Proved the lowering from a small hand-written statement language to MemLoop. The compiler's own MIR is not translated into it (MirToMem.antt, exporting CostLe/mem_eq/peak_eq) and unified stack buffers, 8-byte LE locals, and caller saved-frame slots inside one flat ByteMem on both x86-64 (60 decls) and ARM64 (62 decls), with checked/unchecked equations exported on SingleFrameOutcome."
          , proofDetail = "Replaced fixed-size scratch assumptions with a dynamic non-vacuous max_scratch high-water mark (32 bytes on x86-64 and 24 on ARM64, on the one example loop) and stepped per-instruction micro-semantics on both x86-64 and ARM64 SIMD models — and proved, in the model, that the admitted loops stay in bounds and leave saved return addresses alone."
          , controlNote = "All 4 Nix proof checks (rules, x64-codegen, arm64-codegen, hardening) pass with semantic mutation controls rejected — including valid-32-bit instruction swaps via llvm-mc, SVL threshold/dispatch mutations, +1 nop-per-trip mutants, and OOB-into-frame writes."
          }
        , { commit = "7896e7676"
          , badge = "Dogfooding + UX"
          , title = "PrintableBinary Codec Dogfood, Per-Callee Cost Diagnostics & --weak-contracts"
          , summary = "Gave a fresh LLM a standalone spec for a 256-byte PrintableBinary codec with zero prior context. It proved single-byte round-trip (roundtrip_256), and single-byte injectivity across all 65,536 pairs (encode_byte_injective). The compiler checked cost limits for 52 leaf and dispatch functions. The work also exposed two real compiler bugs (tuple and fixed-size array layouts and --trial --only on #![bounded] crates). The code is in lab/codec/printable_binary/."
          , proofDetail = "Upgraded failed #![bounded] diagnostics to print per-callee symbolic cost breakdowns alongside verbatim AnTT counterexamples, and added --weak-contracts, which warns about a promise that any result would satisfy and about preconditions that nothing can meet. Arbitrary-slice encode_slice/decode_slice composition remains an explicit open follow-up."
          , controlNote = "33 MFIC controls in bounded.sh (7 positive, 6 contract refusals, 18 theorem refusals, 2 diagnostic controls — including tight N vs N-1 boundaries on steps 7/6, mem_bytes 8/7, space 96/95) plus contract_strength_test and lab/codec/printable_binary/check.sh."
          }
        , { commit = "7800668da"
          , badge = "Lean 4.33.1 + WASM"
          , title = "Pure Offline Nix Lean 4.33.1 wasm32 & Fail-Closed AArch64 Reference Models"
          , summary = "Built zero-dependency Lean 4.33.1 operational semantics for wasm32 (imported from Open Rattle) and AArch64 (fail-closed unmapped LDR/LDRB, strict 16-byte SP alignment fault, Darwin x18 prohibition, STP/LDP). The wasm32 model does not cross-check anything of ours yet."
          , proofDetail = "Both models compile with --trust=0, and the check refuses sorryAx and native_decide. One 16-byte example, fill_and_xor, also runs in the ARM64 model, and a script checks that its file and the AnTT file state the same answer."
          , controlNote = "Automated mutation checks reject both a 16-byte model-disagreement patch and a silent-zero unmapped-read patch in A64Test; wired into checks.x86_64-linux.test."
          }
        , { commit = "077adf999"
          , badge = "Stage 1->5 Speed"
          , title = "Bootstrap That Uses More Cores Within the Free Memory"
          , summary = "Replaced the hardcoded 2-job bottleneck in the 5-stage compiler bootstrap with dynamic NIX_BUILD_CORES capped by MemAvailable / 2.5 GiB, so that it runs more jobs at once. The bootstrap still checks that Stage 4 and Stage 5 are identical."
          , proofDetail = "The change is to the build, and proves nothing."
          , controlNote = "We saw a large speedup, and kept no log of it, so the numbers that stood here are gone."
          }
        ]
    }


dayOne : DayEntry
dayOne =
    { dayNumber = 1
    , dateLabel = "2026-12-22"
    , headline = "Day 1 — From Bare Bootstrap to Native #![bounded], Cross-Arch SIMD, and Live antt.wasm"
    , intro = "Foundation day: compile-time contracts on counted steps and modeled buffer traffic in Rattle, compiler-emitted x86-64 AVX2 and ARM64 NEON/SME2 backends with zero runtime stack/bounds guards, hardened AnTT/parser TCB, pure Nix flakes (zero Python, zero Docker), and full AnTT running live in WebAssembly."
    , highlights =
        [ { commit = "e16aa28b5"
          , badge = "Language + Prover"
          , title = "Native #![bounded] & cost { steps, mem_bytes, space } Frontend"
          , summary = "Upstream notes that it has no way yet to rule out running out of stack or heap, and #[total] does not limit running time. We added crate-level opt-in #![bounded] and function-level cost { steps, mem_bytes, space } directly to the compiler frontend (parser with verified AnTT grammar proofs, resolver, statements, and MIR cost extraction)."
          , proofDetail = "AnTT checks inequalities over counts that the compiler makes and that are trusted. A failed inequality can produce a counterexample. Calls generally require cost clauses, with exceptions for trusted core leaves. Async Resume is refused. The algebra is an exact Cost monoid (additive steps/mem_bytes, max transient space)."
          , controlNote = "30/30 positive & negative MFIC controls in bounded.sh — including tight N / N-1 boundaries on every dimension: steps (7 ok / 6 fail), mem_bytes (8 ok / 7 fail), space (96 ok / 95 fail)."
          }
        , { commit = "00d42826a"
          , badge = "Cross-Arch SIMD"
          , title = "Compiler-Emitted x86-64 AVX2 + ARM64 NEON & Apple M4 Max SME2"
          , summary = "Moved away from hand-assembled examples to modular MIR-to-machine emitters (x86_64-emit & arm64-emit) emitting standalone zero-libc ELF and macOS Mach-O executables with zero per-call stack guards and 100% bounds-check elimination on admitted loops."
          , proofDetail = "Parametric AnTT proofs (Rules.Simd, X64Codegen, Arm64Codegen, CrossArchSimd) show that our hand-written x86-64 and ARM64 models of these vector loops produce the same bytes. They don't cover the emitters' own output, which is tested."
          , controlNote = "Scripts run the programs on an x86-64 machine with AVX2 and on an Apple M4 Max. No logs of those runs are in the repository. Mutations of the models and of the emitters have to be refused."
          }
        , { commit = "3662585a8"
          , badge = "Hardening"
          , title = "Modulovalue Parser Fixes, AnTT Deserializer Hardening & a Scan of Proof Files"
          , summary = "Before relying on new frontend features, we hardened both Rattle's parser and AnTT's binary/JSON/scope TCB against publicly disclosed bugs: all three Modulovalue verified-parser defects, #1140 literal patterns, LEB128 wraparound across all 7 decoders, duplicate singleton --@ headers, JSON u32 truncation, and parts of E172 and E291, which the soundness record still lists as open."
          , proofDetail = "Added a text scan that refuses axiom declarations and hidden Unicode characters in the fork's proof files, and one example in which AnTT spots a contradictory pair of preconditions. It does not check our own preconditions."
          , controlNote = "13 new regression tests and the controls in lab/hardening."
          }
        , { commit = "7d1c653db"
          , badge = "WASM + Pure Nix"
          , title = "Full antt.wasm & antt-core.wasm Built 100% Offline in Nix Flake"
          , summary = "Compiled the full AnTT elaborator, parser, typechecker, and fast judge kernel (antt.wasm, 17 MiB gzipped) plus standalone antt-core.wasm (1.7 MiB gzipped) to wasm32-wasip1 via pure offline Nix with -Z build-std=std,panic_unwind and standard Wasm Exception Handling."
          , proofDetail = "No Emscripten, no Python, no Docker, no npm bundler: a zero-dependency in-memory WASI preview1 Web Worker compiles antt.wasm and checks proofs in the Playground tab."
          , controlNote = "5/5 Wasmtime MFIC controls pass (default 256 MiB arena, compact 262k-node browser arena, antt print -> antt-core recheck, false proof TypeMismatch, and tampered-core IndexMismatch)."
          }
        ]
    }


proofLayers : List ProofLayer
proofLayers =
    [ { id = FrontendLayer
      , title = "1. Rattle Frontend (#![bounded] & cost clauses)"
      , subtitle = "Parser grammar proofs + MIR cost extraction"
      , status = "Implemented & Stage 1->5 Bootstrapped"
      , metrics =
            [ ( "Controls", "Broken copies that must be refused" )
            , ( "Diagnostics", "Per-callee breakdown + counterexample" )
            , ( "PrintableBinary", "54 of 56 step limits proved" )
            ]
      , explanation = "A function can limit steps, memory traffic and space in Rattle’s intermediate code. Read each limit separately. For PrintableBinary’s slice encoder and decoder, AnTT proves the step and traffic limits. Where the report says checked, we still trust the compiler’s count. That includes every space limit."
      , honestGap = "These steps do not bound the instructions a processor executes. We still need a proof connecting the intermediate code to the machine code for the same program."
      }
    , { id = MirLayer
      , title = "2. MIR Semantics & Refinement (Rules + MirToMem)"
      , subtitle = "Rules.Agree + Rules.Cost + Rules.MemLoop + MirToMem"
      , status = "Proved in AnTT, for a small hand-written language"
      , metrics =
            [ ( "Memory Model", "WASM-style linear view + proven offsets" )
            , ( "Refinement", "Modeled MIR -> MemLoop + CostLe" )
            , ( "Cost Algebra", "(steps+, mem_bytes+, space max)" )
            ]
      , explanation = "Admitted modeled MIR programs operate over linear byte views with proven offsets and static call-DAG depth bounds. MirToMem.antt proves that a small hand-written language with storage, bounds checks, copied locals and counted loops refines Rules.MemLoop with identical output bytes and exported CostLe / mem_bytes / peak_mem correspondence."
      , honestGap = "No checked parser/validator yet connects serialized compiler MirFile binaries automatically into Rules.MirToMem.MirStmt; general heap allocation, trait objects, and threads remain outside the admitted subset."
      }
    , { id = X64Layer
      , title = "3a. x86-64 Linux ELF Backend (X64Codegen + SingleFrame)"
      , subtitle = "Standalone emitter · AVX2 + scalar tail · %r15-free"
      , status = "Proofs about a model · emitter tested"
      , metrics =
            [ ( "AnTT Proofs", "About the model, not the emitter" )
            , ( "Frame Bound", "32 B of scratch on the one example" )
            , ( "Full Oracle", "4,125 B nonuniform buffer + 0 guards" )
            ]
      , explanation = "Standalone x86_64-emit produces zero-libc Linux ELF binaries with explicit RW non-executable stack and cold CPUID/XGETBV probe included in the startup instruction count. SingleFrame exports checked/unchecked source-eval equations, and X64Codegen.Simd steps lowered micro-instructions directly."
      , honestGap = "The standalone .rt emitter, assembly text printer, llvm-mc, and ld remain in the TCB (checked by full-buffer differential testing and emitter-mutation rebuilds rather than verified extraction). lab/validator/ decodes and executes some linked binaries, on fixed inputs only."
      }
    , { id = Arm64Layer
      , title = "3b. ARM64 ELF & Apple Silicon Mach-O (Arm64Codegen + SingleFrame)"
      , subtitle = "Standalone emitter · x18-free · NEON + SME2 (SVL >= 64)"
      , status = "Proofs about a model · emitter tested"
      , metrics =
            [ ( "Word Audit", "31/31 llvm-mc + 28/28 inst.rt bijection" )
            , ( "Dispatch Model", "SVL >= 64 SME2 · 9-inst short-SVL" )
            , ( "Warm vs Cold", "Memoized _main vs external sysctlbyname" )
            ]
      , explanation = "Pairs a standalone x18-free AArch64 emitter with stepped SIMD micro-semantics, llvm-mc word verification (plus valid-32-bit semantic negative controls), explicit SVL >= 64 / short-SVL fallback modeling, and CrossArchSimd theorems proving bytewise equality of the x86-64 and ARM64 models."
      , honestGap = "The emitter is trusted. It is a standalone tool (arm64-emit), not yet plumbed as `rattle build --target arm64-macos`; Darwin warm certificates exclude first-call external `_sysctlbyname` and OS `dyld` startup, and only one linked Mach-O executable is decoded inside AnTT, on fixed inputs."
      }
    , { id = KernelLayer
      , title = "4. AnTT, Lean 4.33.1 Models & Nix"
      , subtitle = "Native Linux/macOS + wasm32-wasip1 · Zero Python, Zero Docker"
      , status = "Live in this browser via antt.wasm!"
      , metrics =
            [ ( "WASM Binary", "About 17 MiB compressed" )
            , ( "Lean 4.33.1", "One 16-byte ARM64 example" )
            , ( "Reproducibility", "Single flake.lock · Stage 4 == Stage 5" )
            ]
      , explanation = "AnTT checks the proofs. One 16-byte example also runs in a separate Lean model of ARM64, and a script checks that both files state the same answer. The same AnTT Rust workspace compiles to wasm32-wasip1 for live browser verification."
      , honestGap = "The kernel and elaborator have known open soundness holes, listed in antt/docs/soundness-record.md. Native antt check and the browser use the fast judge. Native antt-core defaults to a separate slow kernel for rechecking, and the Aeneas result concerns the rules of that slow kernel; nothing else is cross-checked in Lean; independent multi-host clean rebuilds remain to be published."
      }
    ]


findProofLayer : ProofLayerId -> ProofLayer
findProofLayer target =
    proofLayers
        |> List.filter (\layer -> layer.id == target)
        |> List.head
        |> Maybe.withDefault
            { id = FrontendLayer
            , title = "Frontend"
            , subtitle = ""
            , status = ""
            , metrics = []
            , explanation = ""
            , honestGap = ""
            }
