module Tests exposing (suite)

{-| Unit tests for URL routing, strict JSON decoding, and Cost Monoid `.antt` generation.
-}

import Decode
import DevlogData
import Expect
import Json.Encode as Encode
import Main
import Model exposing (AnTTCommand(..), BackupMode(..), JsInbound(..), Msg(..), PresetId(..), RunState(..), Tab(..), allCommands, parseSearch, routeSearch, verdictWord)
import Presets
import Test exposing (Test, describe, test)
import Test.Html.Event as Event
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import ViewIntro
import ViewPlayground


suite : Test
suite =
    describe "Rattle Show-and-Tell site"
        [ backupTests
        , introTests
        , describe "Devlog navigation"
            [ test "opens the newest entry first and falls back to it for an unknown day" <|
                \_ ->
                    let
                        numbers : List Int
                        numbers =
                            List.map .dayNumber DevlogData.allDays

                        newest : Int
                        newest =
                            DevlogData.latestDay.dayNumber
                    in
                    Expect.equal
                        ( Just newest, Just newest, newest )
                        ( List.head numbers, List.maximum numbers, (DevlogData.findDay -1).dayNumber )
            , test "every day button selects the corresponding entry" <|
                \_ ->
                    DevlogData.allDays
                        |> List.map (\day -> DevlogData.findDay day.dayNumber)
                        |> Expect.equal DevlogData.allDays
            ]
        , commandTests
        , describe "URL route parsing and round-trip"
            [ test "defaults to IntroTab on empty search" <|
                \_ ->
                    parseSearch ""
                        |> Expect.equal { tab = IntroTab, preset = Nothing }
            , test "keeps direct links to the project log" <|
                \_ ->
                    parseSearch "?tab=devlog"
                        |> Expect.equal { tab = DevlogTab, preset = Nothing }
            , test "parses playground tab and preset slug" <|
                \_ ->
                    parseSearch "?tab=playground&preset=cost-fail"
                        |> Expect.equal { tab = PlaygroundTab, preset = Just CostFailPreset }
            , test "ignores unknown preset slugs safely" <|
                \_ ->
                    parseSearch "?tab=playground&preset=nonexistent"
                        |> Expect.equal { tab = PlaygroundTab, preset = Nothing }
            , test "constant space uses its own URL and accepts the old link" <|
                \_ ->
                    let
                        link : String
                        link =
                            "?tab=playground&preset=constant-space"

                        target : { tab : Tab, preset : Maybe PresetId }
                        target =
                            { tab = PlaygroundTab, preset = Just ConstantSpacePreset }
                    in
                    ( routeSearch PlaygroundTab target.preset, parseSearch link, parseSearch "?tab=playground&preset=zlib-bounded-pass" )
                        |> Expect.equal ( link, target, target )
            , test "growing space uses its own URL and accepts the old link" <|
                \_ ->
                    let
                        link : String
                        link =
                            "?tab=playground&preset=growing-space"

                        target : { tab : Tab, preset : Maybe PresetId }
                        target =
                            { tab = PlaygroundTab, preset = Just GrowingSpacePreset }
                    in
                    ( routeSearch PlaygroundTab target.preset, parseSearch link, parseSearch "?tab=playground&preset=zlib-space-fail" )
                        |> Expect.equal ( link, target, target )
            , test "round-trips routeSearch through parseSearch" <|
                \_ ->
                    routeSearch PlaygroundTab (Just BoundsElimPreset)
                        |> parseSearch
                        |> Expect.equal { tab = PlaygroundTab, preset = Just BoundsElimPreset }
            ]
        , describe "The verdict on a run"
            [ test "a check that exits with 0 was accepted" <|
                \_ -> verdictWord CheckCmd 0 |> Expect.equal "ACCEPTED"
            , test "a check that finds a fault was rejected" <|
                \_ -> verdictWord CheckCmd 1 |> Expect.equal "REJECTED"
            , test "a check that was called incorrectly gives no verdict" <|
                \_ -> verdictWord CheckCmd 2 |> Expect.equal "COMMAND FAILED"
            , test "a check that met a limit could not tell" <|
                \_ -> verdictWord CheckCmd 3 |> Expect.equal "INCONCLUSIVE"
            , test "no other command gives a verdict" <|
                \_ ->
                    allCommands
                        |> List.filter (\cmd -> cmd /= CheckCmd)
                        |> List.filter (\cmd -> List.member (verdictWord cmd 0) [ "ACCEPTED", "REJECTED" ])
                        |> Expect.equal []
            ]
        , describe "Strict JSON decoders"
            [ test "decodes valid Flags" <|
                \_ ->
                    Encode.object
                        [ ( "search", Encode.string "?tab=architecture" )
                        , ( "wasmUrl", Encode.string "wasm/antt.wasm.gz" )
                        ]
                        |> Decode.decodeFlags
                        |> Expect.equal (Ok { search = "?tab=architecture", wasmUrl = "wasm/antt.wasm.gz" })
            , test "rejects Flags with missing wasmUrl" <|
                \_ ->
                    Encode.object
                        [ ( "search", Encode.string "" ) ]
                        |> Decode.decodeFlags
                        |> Result.toMaybe
                        |> Expect.equal Nothing
            , test "decodes RunFinished payload" <|
                \_ ->
                    Encode.object
                        [ ( "tag", Encode.string "RunFinished" )
                        , ( "payload"
                          , Encode.object
                                [ ( "requestId", Encode.int 7 )
                                , ( "invocation", Encode.string "antt check /work/src/Lib.antt" )
                                , ( "exitCode", Encode.int 0 )
                                , ( "stdout", Encode.string "" )
                                , ( "stderr", Encode.string "4 declaration(s) admitted" )
                                , ( "elapsedMs", Encode.int 412 )
                                ]
                          )
                        ]
                        |> Decode.decodeJsInbound
                        |> Expect.equal
                            (Ok
                                (InboundRunFinished
                                    { requestId = 7
                                    , result =
                                        { invocation = "antt check /work/src/Lib.antt"
                                        , exitCode = 0
                                        , stdout = ""
                                        , stderr = "4 declaration(s) admitted"
                                        , elapsedMs = 412
                                        }
                                    }
                                )
                            )
            , test "decodes BenchDone payload strictly" <|
                \_ ->
                    Encode.object
                        [ ( "tag", Encode.string "BenchDone" )
                        , ( "payload"
                          , Encode.object
                                [ ( "wikiHex", Encode.string "0x11E60398" )
                                , ( "bufHex", Encode.string "0x59491DE3" )
                                , ( "checksumMatch", Encode.bool True )
                                , ( "oobTrapped", Encode.bool True )
                                , ( "checkedMsX10", Encode.int 337 )
                                , ( "bceMsX10", Encode.int 138 )
                                , ( "checkedMBs", Encode.int 949 )
                                , ( "bceMBs", Encode.int 2319 )
                                , ( "speedupX100", Encode.int 244 )
                                , ( "totalMiB", Encode.int 32 )
                                ]
                          )
                        ]
                        |> Decode.decodeJsInbound
                        |> Expect.equal
                            (Ok
                                (InboundBenchDone
                                    { wikiHex = "0x11E60398"
                                    , bufHex = "0x59491DE3"
                                    , checksumMatch = True
                                    , oobTrapped = True
                                    , checkedMsX10 = 337
                                    , bceMsX10 = 138
                                    , checkedMBs = 949
                                    , bceMBs = 2319
                                    , speedupX100 = 244
                                    , totalMiB = 32
                                    }
                                )
                            )
            , test "rejects malformed inbound tag instead of silently succeeding" <|
                \_ ->
                    Encode.object
                        [ ( "tag", Encode.string "UnexpectedTag" )
                        , ( "payload", Encode.object [] )
                        ]
                        |> Decode.decodeJsInbound
                        |> Result.toMaybe
                        |> Expect.equal Nothing
            ]
        , describe "Cost Monoid AnTT generator"
            [ test "generates valid column-0 unfolding line and expected comment for tight N=7" <|
                \_ ->
                    let
                        src : String
                        src =
                            Presets.buildCostDemoSource { stepA = 3, stepB = 4, budget = 7 }
                    in
                    Expect.all
                        [ \s ->
                            String.contains "\nunfolding add leq step_a step_b declared_budget\n" s
                                |> Expect.equal True
                        , \s ->
                            String.contains "Expect PASS: 3 + 4 = 7 <= 7" s
                                |> Expect.equal True
                        ]
                        src
            , test "generates REJECT comment when N-1 budget is violated" <|
                \_ ->
                    let
                        src : String
                        src =
                            Presets.buildCostDemoSource { stepA = 3, stepB = 4, budget = 6 }
                    in
                    String.contains "Expect REJECT: 3 + 4 = 7 > 6" src
                        |> Expect.equal True
            ]
        , describe "Verified preset obligations (P2-1)"
            [ test "cost-pass checks steps, mem_bytes, peak space, and reversed peak space" <|
                \_ ->
                    let
                        src : String
                        src =
                            (Presets.findPreset CostPassPreset).source
                    in
                    Expect.all
                        [ \s -> String.contains "pub traffic :" s |> Expect.equal True
                        , \s -> String.contains "pub peak :" s |> Expect.equal True
                        , \s -> String.contains "pub peak_rev :" s |> Expect.equal True
                        , \s -> String.contains "pub fits_budget :" s |> Expect.equal True
                        ]
                        src
            , test "constant-space proves O(1) space and exact traffic by induction" <|
                \_ ->
                    let
                        src : String
                        src =
                            (Presets.findPreset ConstantSpacePreset).source
                    in
                    Expect.all
                        [ \s -> String.contains "pub adler32_loop_const_space :" s |> Expect.equal True
                        , \s -> String.contains "pub adler32_exact_traffic :" s |> Expect.equal True
                        , \s -> String.contains "pub adler32_fits_const_space :" s |> Expect.equal True
                        ]
                        src
            , test "growing-space checks O(1)->O(n) stack-space violation" <|
                \_ ->
                    let
                        src : String
                        src =
                            (Presets.findPreset GrowingSpacePreset).source
                    in
                    String.contains "pub adler_rec_violates_const_space :" src
                        |> Expect.equal True
            , test "bounds-elim checks vector chunk BCE, scalar tail BCE, and tail overrun trap" <|
                \_ ->
                    let
                        src : String
                        src =
                            (Presets.findPreset BoundsElimPreset).source
                    in
                    Expect.all
                        [ \s -> String.contains "pub vec_chunk_bce :" s |> Expect.equal True
                        , \s -> String.contains "pub tail_lane0_bce :" s |> Expect.equal True
                        , \s -> String.contains "pub tail_lane1_bce :" s |> Expect.equal True
                        , \s -> String.contains "pub tail_vector_overrun_traps :" s |> Expect.equal True
                        ]
                        src
            ]
        ]


commandTests : Test
commandTests =
    let
        start : Model.Model
        start =
            Main.init
                (Encode.object
                    [ ( "search", Encode.string "?tab=playground" )
                    , ( "wasmUrl", Encode.string "wasm/antt.wasm.gz" )
                    ]
                )
                |> Tuple.first

        step : Msg -> Model.Model -> Model.Model
        step msg model =
            Main.update msg model |> Tuple.first

        clickTest : AnTTCommand -> Test
        clickTest command =
            test (Model.commandToLabel command ++ " starts a run on the edited source in one click") <|
                \_ ->
                    let
                        edited : Model.Model
                        edited =
                            step (UpdateSource "def two : Nat := 2") start
                    in
                    ViewPlayground.viewPlayground edited
                        |> Query.fromHtml
                        |> Query.find [ Selector.tag "button", Selector.containing [ Selector.text (Model.commandToLabel command) ] ]
                        |> Event.simulate Event.click
                        |> Event.toResult
                        |> Result.map (\msg -> step msg edited)
                        |> Result.map (\model -> ( model.command, model.runState, model.source ))
                        |> Expect.equal (Ok ( command, Running edited.nextRequestId, edited.source ))
    in
    describe "Playground commands"
        (List.map clickTest [ CheckCmd, ReportCmd, PrintCmd, FmtCmd ]
            ++ [ test "an older check cannot overwrite a new report after editing" <|
                    \_ ->
                        let
                            report : Model.Model
                            report =
                                start
                                    |> step (RunPlayground CheckCmd)
                                    |> step (UpdateSource "new source")
                                    |> step (RunPlayground ReportCmd)

                            late : Msg
                            late =
                                ReceivedFromJs (Ok (InboundRunFailed { requestId = start.nextRequestId, invocation = "antt check", message = "old" }))
                        in
                        Expect.equal (Running (start.nextRequestId + 1)) (step late report).runState
               ]
        )


backupTests : Test
backupTests =
    describe "Backup model"
        [ test "both examples can be opened as editable playground sources" <|
            \_ ->
                [ Original, Fixed ]
                    |> List.map (\mode -> parseSearch (routeSearch PlaygroundTab (Just (BackupPreset mode))))
                    |> Expect.equal (List.map (\mode -> { tab = PlaygroundTab, preset = Just (BackupPreset mode) }) [ Original, Fixed ])
        , test "the fix changes only the rule for saving zero" <|
            \_ ->
                (Presets.findPreset (BackupPreset Original)).source
                    |> String.replace "save (put nul rest) = save rest" "save (put nul rest) = put nul (put nul (save rest))"
                    |> Expect.equal (Presets.findPreset (BackupPreset Fixed)).source
        ]


introTests : Test
introTests =
    let
        initial : Model.Model
        initial =
            Main.init
                (Encode.object
                    [ ( "search", Encode.string "" )
                    , ( "wasmUrl", Encode.string "wasm/antt.wasm.gz" )
                    ]
                )
                |> Tuple.first

        step : Msg -> Model.Model -> Model.Model
        step msg model =
            Main.update msg model |> Tuple.first

        checkClick : String -> BackupMode -> Test
        checkClick label mode =
            test (label ++ " starts the chosen proof and preserves the playground") <|
                \_ ->
                    let
                        edited : Model.Model
                        edited =
                            step (UpdateSource "visitor draft") initial
                    in
                    ViewIntro.view edited
                        |> Query.fromHtml
                        |> Query.find [ Selector.tag "button", Selector.containing [ Selector.text label ] ]
                        |> Event.simulate Event.click
                        |> Event.toResult
                        |> Result.map (\msg -> step msg edited)
                        |> Result.map (\model -> ( model.backupMode, model.backupState, model.source ))
                        |> Expect.equal (Ok ( mode, Running edited.nextRequestId, edited.source ))

        failed : Msg
        failed =
            ReceivedFromJs (Ok (InboundRunFailed { requestId = initial.nextRequestId, invocation = "antt check", message = "no download" }))
    in
    describe "First page"
        [ checkClick "Check original" Original
        , checkClick "Check the fix" Fixed
        , test "a missing checker gives no verdict and a retry starts another run" <|
            \_ ->
                let
                    afterFailure : Model.Model
                    afterFailure =
                        initial |> step (CheckBackup Fixed) |> step failed
                in
                Expect.equal
                    ( RunError { invocation = "antt check", message = "no download" }, Running (initial.nextRequestId + 1) )
                    ( afterFailure.backupState, (step (CheckBackup Fixed) afterFailure).backupState )
        , test "late replies go only to the matching panel" <|
            \_ ->
                let
                    afterBoth : Model.Model
                    afterBoth =
                        initial |> step (RunPlayground PrintCmd) |> step (CheckBackup Original) |> step failed
                in
                Expect.equal ( Running (initial.nextRequestId + 1), PrintCmd ) ( afterBoth.backupState, afterBoth.command )
        ]
