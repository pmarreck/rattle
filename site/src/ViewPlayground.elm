module ViewPlayground exposing (viewPlayground)

{-| Live in-browser AnTT WebAssembly playground.
Sends presets and arbitrary visitor `.antt` code through the exact same real `antt.wasm` Web Worker.
-}

import Html exposing (Html, button, code, div, h2, h3, label, p, pre, section, span, strong, text, textarea)
import Html.Attributes as Attr
import Html.Events as Events
import Model exposing (AnTTCommand(..), Model, Msg(..), Preset, PresetId, RunResult, RunState(..), WasmState(..), allCommands, commandToLabel, verdictWord)
import Presets


viewPlayground : Model -> Html Msg
viewPlayground model =
    div [ Attr.class "playground-layout" ]
        [ section [ Attr.class "card editor-panel" ]
            [ div [ Attr.class "panel-header" ]
                [ h2 [ Attr.class "section-title" ] [ text "Live AnTT Proof Assistant (Real antt.wasm)" ]
                , viewWasmStatusPill model.wasmState
                ]
            , p [ Attr.class "prose-compact" ]
                [ text "Every check runs locally in your browser Web Worker inside the real compiled "
                , code [] [ text "antt.wasm" ]
                , text " binary (wasm32-wasip1, fast "
                , code [] [ text "antt-judge" ]
                , text " kernel). Edit any line below or pick a preset — zero server calls, zero mocked verdicts."
                ]
            , div [ Attr.class "preset-bar" ]
                (List.map (viewPresetButton model.activePreset) Presets.allPresets)
            , div [ Attr.class "controls-bar" ]
                [ strong [] [ text "Run on the current source" ]
                , div [ Attr.class "cmd-group" ]
                    (List.map (viewCommandButton model) allCommands)
                , div [ Attr.attribute "role" "status" ]
                    [ viewCommandStatus model ]
                ]
            , label [ Attr.class "editor-label", Attr.for "antt-source-editor" ]
                [ text "/work/src/Lib.antt"
                , span [ Attr.class "editor-hint" ] [ text "Editable AnTT source (arbitrary input supported)" ]
                ]
            , textarea
                [ Attr.id "antt-source-editor"
                , Attr.class "source-editor"
                , Attr.value model.source
                , Attr.spellcheck False
                , Attr.rows 22
                , Events.onInput UpdateSource
                ]
                []
            ]
        , section [ Attr.class "card terminal-panel", Attr.id "antt-output", Attr.tabindex -1 ]
            [ div [ Attr.class "panel-header" ]
                [ h3 [ Attr.class "terminal-heading" ] [ text "Output" ]
                , viewRunBadge model.command model.runState
                ]
            , viewWasmFailureBanner model.wasmState
            , viewDecodeWarning model.decodeWarning
            , viewRunOutput model.runState
            , div [ Attr.class "tcb-footnote" ]
                [ strong [] [ text "What you have to trust: " ]
                , text "This browser build runs the full AnTT elaborator and fast "
                , code [] [ text "antt-judge" ]
                , text " kernel in WebAssembly with "
                , code [] [ text "--arena-nodes 262144 --no-cache" ]
                , text ". There is also a slower "
                , code [] [ text "proved" ]
                , text " kernel. Its authors describe a proof about its rules, which they haven't published. It doesn't run in the browser, only on Linux and macOS, from "
                , code [] [ text "nix build .#antt" ]
                , text "."
                ]
            ]
        ]


isRunning : RunState -> Bool
isRunning state =
    case state of
        Running _ ->
            True

        _ ->
            False


viewWasmStatusPill : WasmState -> Html Msg
viewWasmStatusPill state =
    case state of
        WasmIdle ->
            button
                [ Attr.type_ "button"
                , Attr.class "status-pill status-idle"
                , Events.onClick PreloadWasmClicked
                ]
                [ text "WASM: Click to preload (17 MiB gz)" ]

        WasmLoading ->
            span [ Attr.class "status-pill status-loading" ]
                [ text "WASM: Downloading & compiling antt.wasm.gz..." ]

        WasmReady info ->
            let
                mib : Int
                mib =
                    info.wasmBytes // (1024 * 1024)
            in
            span [ Attr.class "status-pill status-ready" ]
                [ text ("WASM Ready (" ++ String.fromInt mib ++ " MiB unpacked · " ++ String.fromInt info.loadMs ++ " ms)") ]

        WasmLoadError _ ->
            button
                [ Attr.type_ "button"
                , Attr.class "status-pill status-error"
                , Events.onClick PreloadWasmClicked
                ]
                [ text "WASM Load Failed — Retry" ]


viewPresetButton : Maybe PresetId -> Preset -> Html Msg
viewPresetButton activePreset preset =
    let
        isSelected : Bool
        isSelected =
            activePreset == Just preset.id

        kindClass : String
        kindClass =
            if preset.expectsPass then
                "preset-pass"

            else
                "preset-fail"

        activeClass : String
        activeClass =
            if isSelected then
                "preset-btn preset-active " ++ kindClass

            else
                "preset-btn " ++ kindClass
    in
    button
        [ Attr.type_ "button"
        , Attr.class activeClass
        , Attr.title preset.summary
        , Events.onClick (SelectPreset preset.id)
        ]
        [ text preset.label ]


viewCommandButton : Model -> AnTTCommand -> Html Msg
viewCommandButton model cmd =
    button
        [ Attr.type_ "button"
        , Attr.classList
            [ ( "cmd-btn", True )
            , ( "cmd-btn-active", model.command == cmd && model.runState /= NotRunYet )
            ]
        , Attr.disabled (isRunning model.runState)
        , Attr.attribute "aria-controls" "antt-output"
        , Events.onClick (RunPlayground cmd)
        ]
        [ text (commandToLabel cmd) ]


viewCommandStatus : Model -> Html Msg
viewCommandStatus model =
    let
        name : String
        name =
            commandToLabel model.command
    in
    case model.runState of
        NotRunYet ->
            text "Only antt check gives a proof verdict."

        Running _ ->
            text ("Running " ++ name ++ "…")

        Finished result ->
            button [ Attr.type_ "button", Attr.class "show-output", Events.onClick ShowOutput ]
                [ text (name ++ " · " ++ verdictWord model.command result.exitCode ++ " · View output") ]

        RunError _ ->
            button [ Attr.type_ "button", Attr.class "show-output", Events.onClick ShowOutput ] [ text (name ++ " failed · View error") ]


viewRunBadge : AnTTCommand -> RunState -> Html Msg
viewRunBadge command state =
    case state of
        NotRunYet ->
            span [ Attr.class "verdict-pill verdict-neutral" ] [ text "Idle" ]

        Running reqId ->
            span [ Attr.class "verdict-pill verdict-running" ] [ text ("Running #" ++ String.fromInt reqId) ]

        Finished res ->
            let
                kind : String
                kind =
                    case ( command, res.exitCode ) of
                        ( CheckCmd, 0 ) ->
                            "verdict-pass"

                        ( CheckCmd, 3 ) ->
                            "verdict-neutral"

                        ( _, 0 ) ->
                            "verdict-neutral"

                        _ ->
                            "verdict-fail"
            in
            span [ Attr.class ("verdict-pill " ++ kind), Attr.id "verdict-badge" ]
                [ text (verdictWord command res.exitCode ++ " · exit " ++ String.fromInt res.exitCode ++ " · " ++ String.fromInt res.elapsedMs ++ " ms") ]

        RunError _ ->
            span [ Attr.class "verdict-pill verdict-fail", Attr.id "verdict-badge" ] [ text "EXECUTION ERROR" ]


viewWasmFailureBanner : WasmState -> Html Msg
viewWasmFailureBanner state =
    case state of
        WasmLoadError errMsg ->
            div [ Attr.class "error-banner", Attr.id "wasm-error-banner" ]
                [ strong [] [ text "Could not load real antt.wasm: " ]
                , text errMsg
                , p [ Attr.class "error-hint" ]
                    [ text "This playground refuses to mock or replay results. Check network/asset access to wasm/antt.wasm.gz and retry." ]
                ]

        _ ->
            text ""


viewDecodeWarning : Maybe String -> Html Msg
viewDecodeWarning maybeErr =
    case maybeErr of
        Just msg ->
            div [ Attr.class "error-banner" ]
                [ strong [] [ text "Worker protocol decode error: " ]
                , text msg
                ]

        Nothing ->
            text ""


viewRunOutput : RunState -> Html Msg
viewRunOutput state =
    case state of
        NotRunYet ->
            div [ Attr.class "terminal-empty" ]
                [ p [] [ text "Choose antt check to check the proofs. Use report, print or fmt to inspect the source." ]
                , p [ Attr.class "terminal-sub" ] [ text "Opening the playground loads AnTT, about 17 MiB. The first run may take a moment." ]
                ]

        Running _ ->
            div [ Attr.class "terminal-empty" ]
                [ p [] [ text "Executing real antt.wasm inside Web Worker..." ] ]

        RunError info ->
            div [ Attr.class "terminal-body", Attr.id "wasm-run-error" ]
                [ div [ Attr.class "invocation-line" ]
                    [ span [ Attr.class "prompt-sigil" ] [ text "$ " ]
                    , code [] [ text info.invocation ]
                    ]
                , pre [ Attr.class "stream-box stream-err" ]
                    [ code [] [ text ("WASM worker error: " ++ info.message) ] ]
                ]

        Finished res ->
            viewFinishedOutput res


viewFinishedOutput : RunResult -> Html Msg
viewFinishedOutput res =
    let
        hasStdout : Bool
        hasStdout =
            not (String.isEmpty (String.trim res.stdout))

        hasStderr : Bool
        hasStderr =
            not (String.isEmpty (String.trim res.stderr))
    in
    div [ Attr.class "terminal-body", Attr.id "wasm-run-output" ]
        [ div [ Attr.class "invocation-line" ]
            [ span [ Attr.class "prompt-sigil" ] [ text "$ " ]
            , code [] [ text res.invocation ]
            ]
        , if hasStdout then
            div [ Attr.class "stream-section" ]
                [ span [ Attr.class "stream-label" ] [ text "stdout" ]
                , pre [ Attr.class "stream-box stream-out", Attr.id "wasm-stdout" ]
                    [ code [] [ text res.stdout ] ]
                ]

          else
            text ""
        , if hasStderr then
            div [ Attr.class "stream-section" ]
                [ span [ Attr.class "stream-label" ] [ text "stderr" ]
                , pre [ Attr.class "stream-box stream-err", Attr.id "wasm-stderr" ]
                    [ code [] [ text res.stderr ] ]
                ]

          else
            text ""
        , if not hasStdout && not hasStderr then
            pre [ Attr.class "stream-box stream-out" ]
                [ code [] [ text "(no stdout/stderr output)" ] ]

          else
            text ""
        ]
