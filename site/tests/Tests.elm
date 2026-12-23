module Tests exposing (suite)

{-| Unit tests for URL routing, strict JSON decoding, and Cost Monoid `.antt` generation.
-}

import Decode
import Expect
import Json.Encode as Encode
import Model exposing (JsInbound(..), PresetId(..), Tab(..), parseSearch, routeSearch)
import Presets
import Test exposing (Test, describe, test)


suite : Test
suite =
    describe "Rattle Show-and-Tell site"
        [ describe "URL route parsing and round-trip"
            [ test "defaults to DevlogTab on empty search" <|
                \_ ->
                    parseSearch ""
                        |> Expect.equal { tab = DevlogTab, preset = Nothing }
            , test "parses playground tab and preset slug" <|
                \_ ->
                    parseSearch "?tab=playground&preset=cost-fail"
                        |> Expect.equal { tab = PlaygroundTab, preset = Just CostFailPreset }
            , test "ignores unknown preset slugs safely" <|
                \_ ->
                    parseSearch "?tab=playground&preset=nonexistent"
                        |> Expect.equal { tab = PlaygroundTab, preset = Nothing }
            , test "round-trips routeSearch through parseSearch" <|
                \_ ->
                    routeSearch PlaygroundTab (Just BoundsElimPreset)
                        |> parseSearch
                        |> Expect.equal { tab = PlaygroundTab, preset = Just BoundsElimPreset }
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
