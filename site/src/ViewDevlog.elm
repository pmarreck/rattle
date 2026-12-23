module ViewDevlog exposing
    ( viewArchitecture
    , viewDevlog
    )

{-| Chronological Show-and-Tell engineering devlog and interactive Proof Pyramid views.
-}

import DevlogData
import Html exposing (Html, a, article, aside, button, code, dd, details, div, dl, dt, h2, h3, header, img, input, label, p, pre, section, span, strong, summary, text)
import Html.Attributes as Attr
import Html.Events as Events
import Model exposing (CostDemo, DayEntry, DevlogHighlight, Model, Msg(..), ProofLayer, ProofLayerId, Tab(..), allProofLayerIds, routeSearch)


viewDevlog : Model -> Html Msg
viewDevlog model =
    let
        entry : DayEntry
        entry =
            DevlogData.findDay model.selectedDay
    in
    div [ Attr.class "devlog-grid" ]
        [ section [ Attr.class "devlog-main" ]
            [ viewDayStrip model.selectedDay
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
            [ viewCostMonoidBuilder model.costDemo
            , viewWhyNixCard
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
            [ dt [] [ text "What is mechanically proved" ]
            , dd [] [ text item.proofDetail ]
            , dt [] [ text "MFIC verification & controls" ]
            , dd [] [ text item.controlNote ]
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
        , h3 [ Attr.class "card-title" ] [ text "Try the #![bounded] Cost Tightness Boundary" ]
        , p [ Attr.class "prose-compact" ]
            [ text "Adjust the step counts and declared budget below, then click the button to generate real AnTT proof code and verify it live in WebAssembly." ]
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
            [ text "You cannot claim bit-exact deterministic builds while running your compiler test suite on ambient host Python and mutable Docker layers. Every proof, binary, and this entire Elm + antt.wasm site builds offline from one pinned flake.lock." ]
        , pre [ Attr.class "code-snippet" ]
            [ code []
                [ text "nix build .#antt-wasm\nnix build .#checks.x86_64-linux.antt-wasm\nnix build .#checks.x86_64-linux.x86_64-emit\nnix build .#checks.x86_64-linux.arm64-emit" ]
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
            [ h2 [ Attr.class "section-title" ] [ text "Proof Pyramid: Rattle Source -> Verified Machine Bytes" ]
            , p [ Attr.class "prose" ]
                [ text "Select any layer below to inspect what is mechanically verified in AnTT today, its exact MFIC controls, and what still sits inside the honest Trusted Computing Base (TCB)." ]
            , div [ Attr.class "svg-frame" ]
                [ img
                    [ Attr.src "assets/proof-pyramid.svg"
                    , Attr.alt "Rattle Fork Proof Pyramid diagram from #![bounded] frontend through MIR determinism to x86-64 AVX2 and ARM64 NEON/SME2 machine code"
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
                [ summary [ Attr.class "tcb-summary" ] [ text "Honest Trust Boundary & Open Gaps" ]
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
