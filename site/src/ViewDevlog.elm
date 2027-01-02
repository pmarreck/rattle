module ViewDevlog exposing
    ( viewArchitecture
    , viewDevlog
    )

{-| Chronological Show-and-Tell engineering devlog and interactive Proof Pyramid views.
-}

import DevlogData
import Html exposing (Html, a, article, aside, button, code, dd, details, div, dl, dt, h2, h3, header, img, input, label, li, p, pre, section, span, strong, summary, text, ul)
import Html.Attributes as Attr
import Html.Events as Events
import Model exposing (AdlerBenchResult, BenchState(..), CostDemo, DayEntry, DevlogHighlight, Model, Msg(..), PresetId(..), ProofLayer, ProofLayerId, Tab(..), allProofLayerIds, routeSearch)


mficGistUrl : String
mficGistUrl =
    "https://gist.github.com/pmarreck/b30aa3ca69cb70a5526f8a63ab8c8d7e"


viewMficLink : String -> Html Msg
viewMficLink labelText =
    a
        [ Attr.href mficGistUrl
        , Attr.class "inline-link"
        , Attr.target "_blank"
        , Attr.rel "noopener noreferrer"
        ]
        [ text labelText ]


viewDevlog : Model -> Html Msg
viewDevlog model =
    let
        entry : DayEntry
        entry =
            DevlogData.findDay model.selectedDay
    in
    div [ Attr.class "devlog-grid" ]
        [ section [ Attr.class "devlog-main" ]
            [ viewPlainEnglishHero
            , viewDayStrip model.selectedDay
            , article [ Attr.class "day-entry" ]
                [ header [ Attr.class "day-header" ]
                    [ span [ Attr.class "mono-pill" ] [ text ("Day " ++ String.fromInt entry.dayNumber ++ " · " ++ entry.dateLabel) ]
                    , h2 [ Attr.class "day-title" ] [ text entry.headline ]
                    , p [ Attr.class "prose" ] [ text entry.intro ]
                    ]
                , div [ Attr.class "highlights-grid" ]
                    (List.map viewHighlight entry.highlights)
                ]
            ]
        , aside [ Attr.class "devlog-aside" ]
            [ viewSpaceModelDemoCard model.benchState
            , viewCostMonoidBuilder model.costDemo
            , viewWhyNixCard
            ]
        ]


viewPlainEnglishHero : Html Msg
viewPlainEnglishHero =
    section [ Attr.class "card hero-explainer" ]
        [ span [ Attr.class "badge" ] [ text "In Plain English" ]
        , h2 [ Attr.class "section-title" ] [ text "Compiler-checked resource limits & cross-architecture SIMD models" ]
        , p [ Attr.class "prose" ]
            [ text "A parser or codec can crash, panic or hang on hostile input. We added compiler-checked resource contracts ("
            , code [] [ text "#![bounded]" ]
            , text ") to Rattle and proved that modeled bytewise operations agree across x86-64 and ARM64 vector widths. Our standalone backends emit native code for a restricted subset without per-call stack guards or runtime loop bounds checks and are tested on AMD and Apple Silicon hardware — and no proof connects them to the linked executables yet."
            ]
        , ul [ Attr.class "hero-points" ]
            [ li []
                [ strong [] [ text "Why proofs and speed align: " ]
                , text "When "
                , code [] [ text "AnTT" ]
                , text " proves that an index is in range, a check for it at run time is unnecessary. Our standalone x86-64 AVX2 and ARM64 NEON / Apple M4 SME2 emitters leave out stack probes and loop bounds checks after an analysis of their own. That analysis is tested and not proved, so the emitters are still trusted."
                ]
            , li []
                [ strong [] [ text "How we keep proofs honest: " ]
                , text "We test our claims with "
                , viewMficLink "Mechanically-Falsifiable Independent Controls (MFIC)"
                , text " — automated tight N vs N-1 boundaries, llvm-mc word checks, full-buffer differential oracles, and mutation tests that require selected changes to fail. They catch only what we thought to test, and we correct this page when an audit finds more."
                ]
            , li []
                [ strong [] [ text "Live in this browser right now: " ]
                , text "Run our real "
                , code [] [ text "antt.wasm" ]
                , text " proof checker on a small hand-written model of stack space. The browser checks a recurrence for space and traffic, then times two hand-written Wasm loops, one with explicit guards and one without."
                ]
            ]
        ]


viewDayStrip : Int -> Html Msg
viewDayStrip selectedDay =
    div [ Attr.class "day-strip" ]
        (List.map
            (\day ->
                let
                    isActive : Bool
                    isActive =
                        day.dayNumber == selectedDay
                in
                button
                    [ Attr.type_ "button"
                    , Attr.class
                        (if isActive then
                            "day-btn day-btn-active"

                         else
                            "day-btn"
                        )
                    , Events.onClick (SelectDay day.dayNumber)
                    ]
                    [ text ("Day " ++ String.fromInt day.dayNumber ++ " (" ++ day.dateLabel ++ ")") ]
            )
            DevlogData.allDays
        )


viewHighlight : DevlogHighlight -> Html Msg
viewHighlight item =
    article [ Attr.class "card highlight-card" ]
        [ div [ Attr.class "card-top" ]
            [ span [ Attr.class "badge" ] [ text item.badge ]
            , code [ Attr.class "commit-chip" ] [ text item.commit ]
            ]
        , h3 [ Attr.class "card-title" ] [ text item.title ]
        , p [ Attr.class "prose" ] [ text item.summary ]
        , dl [ Attr.class "meta-dl" ]
            [ dt [] [ text "What was proved or checked" ]
            , dd [] [ text item.proofDetail ]
            , dt []
                [ viewMficLink "MFIC"
                , text " verification & controls"
                ]
            , dd [] [ text item.controlNote ]
            ]
        , if item.commit == "loop-exit" then
            Html.table [ Attr.class "exit-costs" ]
                [ Html.caption [] [ text "Last check of the example loop" ]
                , Html.thead []
                    [ Html.tr []
                        [ Html.th [] [ text "Estimate" ]
                        , Html.th [] [ text "Bytes moved" ]
                        ]
                    ]
                , Html.tbody []
                    [ Html.tr [] [ Html.th [] [ text "Full iteration" ], Html.td [] [ text "4" ] ]
                    , Html.tr [] [ Html.th [] [ text "Proved exit" ], Html.td [] [ text "0" ] ]
                    ]
                ]

          else if item.commit == "slice-costs" then
            details [ Attr.class "tcb-disclosure" ]
                [ summary [ Attr.class "tcb-summary" ] [ text "How to check this yourself" ]
                , p [ Attr.class "prose-compact" ]
                    [ text "Find "
                    , code [] [ text "encode_slice" ]
                    , text " in the PrintableBinary report. The step_limit and mem_bytes_limit columns say "
                    , strong [] [ text "proved" ]
                    , text ". The space_limit column says "
                    , strong [] [ text "checked" ]
                    , text ". These are limits on one call in the intermediate code. They give no bound here on CPU time or native stack use."
                    ]
                , a
                    [ Attr.href "https://github.com/pmarreck/rattle/tree/main/lab/codec/costs"
                    , Attr.class "inline-link"
                    ]
                    [ text "See the edit, the report and how to rerun the proofs" ]
                ]

          else
            text ""
        ]


viewSpaceModelDemoCard : BenchState -> Html Msg
viewSpaceModelDemoCard benchState =
    section [ Attr.class "card interactive-card" ]
        [ span [ Attr.class "badge" ] [ text "Live Browser Demo · Real WASM" ]
        , h3 [ Attr.class "card-title" ] [ text "A Toy Space Model & Two Wasm Loops" ]
        , p [ Attr.class "prose-compact" ]
            [ text "Watch "
            , code [] [ text "antt.wasm" ]
            , text " refuse a false equation about a small hand-written space model, then time two hand-written Wasm loops on your own CPU, one with explicit guards and one without."
            ]
        , div [ Attr.class "demo-btn-stack" ]
            [ button
                [ Attr.type_ "button"
                , Attr.class "danger-btn"
                , Events.onClick (LaunchPresetInWasm GrowingSpacePreset)
                ]
                [ text "Break the O(1) Space Model in antt.wasm ->" ]
            , button
                [ Attr.type_ "button"
                , Attr.class "secondary-btn"
                , Events.onClick (LaunchPresetInWasm ConstantSpacePreset)
                ]
                [ text "Prove constant space and linear traffic in the model ->" ]
            , button
                [ Attr.type_ "button"
                , Attr.class "primary-btn"
                , Attr.disabled (benchState == BenchRunning)
                , Events.onClick RunAdlerBenchClicked
                ]
                [ text
                    (if benchState == BenchRunning then
                        "Running 351-byte adler32_bench.wasm..."

                     else
                        "Run Live Wasm Adler-32 BCE Benchmark (32 MiB)"
                    )
                ]
            ]
        , viewBenchState benchState
        ]


viewBenchState : BenchState -> Html Msg
viewBenchState state =
    case state of
        BenchIdle ->
            p [ Attr.class "bench-note" ]
                [ text "Two hand-written loops for the same checksum (Adler-32), in "
                , code [] [ text "adler32_bench.wasm" ]
                , text ". One walks an index and checks bounds and a stack limit on every byte. The other walks a pointer with no explicit guards, though WebAssembly itself still checks its memory. The ratio is not a measurement of Rattle."
                ]

        BenchRunning ->
            p [ Attr.class "bench-note" ] [ text "Compiling & executing adler32_bench.wasm on your CPU..." ]

        BenchError errMsg ->
            div [ Attr.class "error-banner" ]
                [ strong [] [ text "Benchmark failed: " ]
                , text errMsg
                ]

        BenchDone res ->
            viewBenchDone res


formatTenths : Int -> String
formatTenths tenths =
    String.fromInt (tenths // 10) ++ "." ++ String.fromInt (modBy 10 tenths)


formatHundredths : Int -> String
formatHundredths hundredths =
    let
        frac : Int
        frac =
            modBy 100 hundredths

        pad : String
        pad =
            if frac < 10 then
                "0" ++ String.fromInt frac

            else
                String.fromInt frac
    in
    String.fromInt (hundredths // 100) ++ "." ++ pad


viewBenchDone : AdlerBenchResult -> Html Msg
viewBenchDone res =
    div [ Attr.class "bench-results" ]
        [ div [ Attr.class "bench-headline" ]
            [ span [ Attr.class "verdict-pill verdict-pass" ]
                [ text ("Ratio of the two loops: " ++ formatHundredths res.speedupX100 ++ "x") ]
            , span [ Attr.class "mono-sub" ]
                [ text (String.fromInt res.totalMiB ++ " MiB scanned") ]
            ]
        , div [ Attr.class "metrics-grid" ]
            [ viewMetric ( "Checked (guards)", String.fromInt res.checkedMBs ++ " MB/s (" ++ formatTenths res.checkedMsX10 ++ " ms)" )
            , viewMetric ( "No explicit guards", String.fromInt res.bceMBs ++ " MB/s (" ++ formatTenths res.bceMsX10 ++ " ms)" )
            , viewMetric ( "Wikipedia RFC 1950", res.wikiHex )
            , viewMetric
                ( "Bit-Identity & OOB Trap"
                , if res.checksumMatch && res.oobTrapped then
                    res.bufHex ++ " · OOB trapped"

                  else
                    "MISMATCH"
                )
            ]
        ]


viewCostMonoidBuilder : CostDemo -> Html Msg
viewCostMonoidBuilder demo =
    let
        totalSteps : Int
        totalSteps =
            demo.stepA + demo.stepB

        withinBudget : Bool
        withinBudget =
            totalSteps <= demo.budget

        verdictClass : String
        verdictClass =
            if withinBudget then
                "verdict-pill verdict-pass"

            else
                "verdict-pill verdict-fail"

        verdictLabel : String
        verdictLabel =
            if withinBudget then
                "Predicted: ADMITTED (" ++ String.fromInt totalSteps ++ " <= " ++ String.fromInt demo.budget ++ ")"

            else
                "Predicted: REJECTED (" ++ String.fromInt totalSteps ++ " > " ++ String.fromInt demo.budget ++ ")"
    in
    section [ Attr.class "card interactive-card" ]
        [ span [ Attr.class "badge" ] [ text "Interactive -> Live antt.wasm" ]
        , h3 [ Attr.class "card-title" ] [ text "Try an Off-by-One Budget" ]
        , p [ Attr.class "prose-compact" ]
            [ text "Slide the budget one step below the sum (N-1) to watch the proof checker reject a sum that is over budget, then restore N to watch it pass. This checks a sum, and not a Rattle function." ]
        , div [ Attr.class "slider-group" ]
            [ viewSlider "step_a (steps)" demo.stepA 1 10 AdjustStepA
            , viewSlider "step_b (steps)" demo.stepB 1 10 AdjustStepB
            , viewSlider "declared_budget (steps)" demo.budget 1 20 AdjustBudget
            ]
        , div [ Attr.class "cost-summary" ]
            [ span [ Attr.class verdictClass ] [ text verdictLabel ]
            ]
        , button
            [ Attr.type_ "button"
            , Attr.class "primary-btn"
            , Events.onClick ProveCostDemoInWasm
            ]
            [ text "Generate .antt & Prove Live in antt.wasm ->" ]
        ]


viewSlider : String -> Int -> Int -> Int -> (Int -> Msg) -> Html Msg
viewSlider title val minVal maxVal toMsg =
    let
        handleInput : String -> Msg
        handleInput raw =
            raw
                |> String.toInt
                |> Maybe.withDefault val
                |> toMsg
    in
    label [ Attr.class "slider-row" ]
        [ span [ Attr.class "slider-label" ]
            [ text title
            , strong [ Attr.class "mono" ] [ text (String.fromInt val) ]
            ]
        , input
            [ Attr.type_ "range"
            , Attr.min (String.fromInt minVal)
            , Attr.max (String.fromInt maxVal)
            , Attr.value (String.fromInt val)
            , Events.onInput handleInput
            , Attr.class "range-input"
            ]
            []
        ]


viewWhyNixCard : Html Msg
viewWhyNixCard =
    section [ Attr.class "card" ]
        [ span [ Attr.class "badge" ] [ text "Design Philosophy" ]
        , h3 [ Attr.class "card-title" ] [ text "Why Pure Nix Flakes & Proof Depth Matter" ]
        , p [ Attr.class "prose-compact" ]
            [ text "This site, AnTT, the Lean 4.33.1 reference models and the Nix checks are built from one flake with pinned inputs. An independent rebuild on another host is still to be done." ]
        , pre [ Attr.class "code-snippet" ]
            [ code []
                [ text "nix build .#antt-wasm\nnix build .#checks.x86_64-linux.antt-wasm\nnix build .#checks.x86_64-linux.lean-models\nnix build .#checks.x86_64-linux.x86_64-emit" ]
            ]
        , p [ Attr.class "prose-compact" ]
            [ a
                [ Attr.href (routeSearch ArchitectureTab Nothing)
                , Attr.class "inline-link"
                , Events.onClick (SelectTab ArchitectureTab)
                ]
                [ text "Inspect the full Proof Pyramid & honest TCB ->" ]
            ]
        ]


viewArchitecture : Model -> Html Msg
viewArchitecture model =
    let
        activeLayer : ProofLayer
        activeLayer =
            DevlogData.findProofLayer model.selectedLayer
    in
    div [ Attr.class "arch-layout" ]
        [ section [ Attr.class "card arch-diagram-card" ]
            [ h2 [ Attr.class "section-title" ] [ text "The Pieces Between Rattle Source and Machine Bytes" ]
            , p [ Attr.class "prose" ]
                [ text "Select a layer to see what is proved, what is only tested, and what is still trusted. No proof joins layer 1 to layer 2, or layer 2 to the emitted bytes, yet. The tests are "
                , viewMficLink "MFIC (Mechanically-Falsifiable Independent Controls)"
                , text ": deliberately broken copies that the checks have to refuse."
                ]
            , div [ Attr.class "svg-frame" ]
                [ img
                    [ Attr.src "assets/proof-pyramid.svg"
                    , Attr.alt "Diagram of the frontend, the model of its intermediate code, the x86-64 and ARM64 models, and the proof checker, with dashed links where no proof joins them"
                    , Attr.class "pyramid-img"
                    ]
                    []
                ]
            , div [ Attr.class "layer-picker" ]
                (List.map (viewLayerButton model.selectedLayer) allProofLayerIds)
            ]
        , aside [ Attr.class "card layer-detail-card" ]
            [ span [ Attr.class "badge" ] [ text activeLayer.status ]
            , h3 [ Attr.class "card-title" ] [ text activeLayer.title ]
            , p [ Attr.class "mono-sub" ] [ text activeLayer.subtitle ]
            , p [ Attr.class "prose" ] [ text activeLayer.explanation ]
            , div [ Attr.class "metrics-grid" ]
                (List.map viewMetric activeLayer.metrics)
            , details [ Attr.class "tcb-disclosure", Attr.attribute "open" "open" ]
                [ summary [ Attr.class "tcb-summary" ] [ text "What Is Trusted, and What Is Missing" ]
                , p [ Attr.class "prose-compact tcb-text" ] [ text activeLayer.honestGap ]
                ]
            ]
        ]


viewLayerButton : ProofLayerId -> ProofLayerId -> Html Msg
viewLayerButton selectedId layerId =
    let
        layer : ProofLayer
        layer =
            DevlogData.findProofLayer layerId

        isSelected : Bool
        isSelected =
            selectedId == layerId
    in
    button
        [ Attr.type_ "button"
        , Attr.class
            (if isSelected then
                "layer-btn layer-btn-active"

             else
                "layer-btn"
            )
        , Events.onClick (SelectLayer layerId)
        ]
        [ span [ Attr.class "layer-btn-title" ] [ text layer.title ]
        , span [ Attr.class "layer-btn-sub" ] [ text layer.subtitle ]
        ]


viewMetric : ( String, String ) -> Html Msg
viewMetric ( labelText, valueText ) =
    div [ Attr.class "metric-box" ]
        [ span [ Attr.class "metric-label" ] [ text labelText ]
        , strong [ Attr.class "metric-value mono" ] [ text valueText ]
        ]
