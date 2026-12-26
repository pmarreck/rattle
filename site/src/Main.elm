port module Main exposing (init, main, update)

{-| Root Elm application for the Rattle Fork Engineering Show-and-Tell & Live AnTT WASM Playground.
-}

import Browser
import Browser.Dom
import Decode
import DevlogData
import Html exposing (Html, a, div, footer, h1, header, main_, nav, p, text)
import Html.Attributes as Attr
import Html.Events as Events
import Json.Decode as JsonDecode
import Json.Encode as Encode
import Model
    exposing
        ( AnTTCommand(..)
        , BackupMode(..)
        , BenchState(..)
        , JsInbound(..)
        , Model
        , Msg(..)
        , Preset
        , PresetId
        , ProofLayerId(..)
        , RunState(..)
        , Tab(..)
        , WasmState(..)
        , allTabs
        , commandToArg
        , parseSearch
        , routeSearch
        , routeTitle
        )
import Presets
import Task
import ViewDevlog
import ViewIntro
import ViewPlayground


port toJs : Encode.Value -> Cmd msg


port fromJs : (JsonDecode.Value -> msg) -> Sub msg


main : Program JsonDecode.Value Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , subscriptions = subscriptions
        , view = view
        }


init : JsonDecode.Value -> ( Model, Cmd Msg )
init rawFlags =
    let
        decoded : { search : String, wasmUrl : String, warn : Maybe String }
        decoded =
            case Decode.decodeFlags rawFlags of
                Ok flags ->
                    { search = flags.search, wasmUrl = flags.wasmUrl, warn = Nothing }

                Err err ->
                    { search = "", wasmUrl = "wasm/antt.wasm.gz", warn = Just ("Flags decode error: " ++ err) }

        parsed : { tab : Tab, preset : Maybe PresetId }
        parsed =
            parseSearch decoded.search

        initialPreset : Preset
        initialPreset =
            parsed.preset
                |> Maybe.map Presets.findPreset
                |> Maybe.withDefault Presets.defaultPreset

        initialModel : Model
        initialModel =
            { activeTab = parsed.tab
            , selectedDay = DevlogData.latestDay.dayNumber
            , selectedLayer = FrontendLayer
            , activePreset = Just initialPreset.id
            , command = CheckCmd
            , source = initialPreset.source
            , wasmUrl = decoded.wasmUrl
            , wasmState =
                if parsed.tab == PlaygroundTab then
                    WasmLoading

                else
                    WasmIdle
            , backupMode = Original
            , backupState = NotRunYet
            , runState = NotRunYet
            , benchState = BenchIdle
            , nextRequestId = 1
            , costDemo = { stepA = 3, stepB = 4, budget = 7 }
            , decodeWarning = decoded.warn
            }

        initCmd : Cmd Msg
        initCmd =
            if parsed.tab == PlaygroundTab then
                sendPreloadWasm

            else
                Cmd.none
    in
    ( initialModel, initCmd )


subscriptions : Model -> Sub Msg
subscriptions _ =
    fromJs (Decode.decodeJsInbound >> ReceivedFromJs)


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        SelectTab tab ->
            let
                shouldPreload : Bool
                shouldPreload =
                    tab == PlaygroundTab && model.wasmState == WasmIdle

                nextWasmState : WasmState
                nextWasmState =
                    if shouldPreload then
                        WasmLoading

                    else
                        model.wasmState

                preloadCmd : Cmd Msg
                preloadCmd =
                    if shouldPreload then
                        sendPreloadWasm

                    else
                        Cmd.none
            in
            ( { model | activeTab = tab, wasmState = nextWasmState }
            , Cmd.batch
                [ sendPushUrl tab model.activePreset
                , preloadCmd
                ]
            )

        SelectDay dayNum ->
            ( { model | selectedDay = dayNum }, Cmd.none )

        SelectLayer layerId ->
            ( { model | selectedLayer = layerId }, Cmd.none )

        SelectPreset presetId ->
            let
                preset : Preset
                preset =
                    Presets.findPreset presetId
            in
            ( { model
                | activePreset = Just presetId
                , source = preset.source
                , runState = NotRunYet
              }
            , sendPushUrl model.activeTab (Just presetId)
            )

        LaunchPresetInWasm presetId ->
            let
                preset : Preset
                preset =
                    Presets.findPreset presetId

                reqId : Int
                reqId =
                    model.nextRequestId

                nextWasmState : WasmState
                nextWasmState =
                    loadingUnlessReady model.wasmState
            in
            ( { model
                | activeTab = PlaygroundTab
                , activePreset = Just presetId
                , command = CheckCmd
                , source = preset.source
                , nextRequestId = reqId + 1
                , runState = Running reqId
                , wasmState = nextWasmState
                , decodeWarning = Nothing
              }
            , Cmd.batch
                [ sendPushUrl PlaygroundTab (Just presetId)
                , sendRunAnTT reqId CheckCmd preset.source
                ]
            )

        RunAdlerBenchClicked ->
            ( { model | benchState = BenchRunning }
            , sendRunAdlerBench
            )

        UpdateSource newSource ->
            ( { model
                | source = newSource
                , activePreset = Nothing
                , runState = NotRunYet
              }
            , Cmd.none
            )

        PreloadWasmClicked ->
            ( { model | wasmState = WasmLoading }, sendPreloadWasm )

        ShowOutput ->
            ( model, Browser.Dom.focus "antt-output" |> Task.attempt (always OutputFocused) )

        OutputFocused ->
            ( model, Cmd.none )

        CheckBackup mode ->
            let
                reqId : Int
                reqId =
                    model.nextRequestId
            in
            ( { model
                | backupMode = mode
                , backupState = Running reqId
                , nextRequestId = reqId + 1
                , wasmState = loadingUnlessReady model.wasmState
                , decodeWarning = Nothing
              }
            , sendRunAnTT reqId CheckCmd (Presets.findPreset (Model.BackupPreset mode)).source
            )

        RunPlayground command ->
            let
                reqId : Int
                reqId =
                    model.nextRequestId

                nextWasmState : WasmState
                nextWasmState =
                    loadingUnlessReady model.wasmState
            in
            ( { model
                | command = command
                , nextRequestId = reqId + 1
                , runState = Running reqId
                , wasmState = nextWasmState
                , decodeWarning = Nothing
              }
            , sendRunAnTT reqId command model.source
            )

        AdjustStepA val ->
            let
                current : { stepA : Int, stepB : Int, budget : Int }
                current =
                    model.costDemo
            in
            ( { model | costDemo = { current | stepA = clamp 1 10 val } }, Cmd.none )

        AdjustStepB val ->
            let
                current : { stepA : Int, stepB : Int, budget : Int }
                current =
                    model.costDemo
            in
            ( { model | costDemo = { current | stepB = clamp 1 10 val } }, Cmd.none )

        AdjustBudget val ->
            let
                current : { stepA : Int, stepB : Int, budget : Int }
                current =
                    model.costDemo
            in
            ( { model | costDemo = { current | budget = clamp 1 20 val } }, Cmd.none )

        ProveCostDemoInWasm ->
            let
                generated : String
                generated =
                    Presets.buildCostDemoSource model.costDemo

                reqId : Int
                reqId =
                    model.nextRequestId

                nextWasmState : WasmState
                nextWasmState =
                    loadingUnlessReady model.wasmState
            in
            ( { model
                | activeTab = PlaygroundTab
                , activePreset = Nothing
                , command = CheckCmd
                , source = generated
                , nextRequestId = reqId + 1
                , runState = Running reqId
                , wasmState = nextWasmState
                , decodeWarning = Nothing
              }
            , Cmd.batch
                [ sendPushUrl PlaygroundTab Nothing
                , sendRunAnTT reqId CheckCmd generated
                ]
            )

        ReceivedFromJs (Err errMsg) ->
            ( { model | decodeWarning = Just errMsg }, Cmd.none )

        ReceivedFromJs (Ok inbound) ->
            handleInbound inbound model


loadingUnlessReady : WasmState -> WasmState
loadingUnlessReady state =
    case state of
        WasmReady _ ->
            state

        _ ->
            WasmLoading


completeRun : Int -> RunState -> Model -> ( Model, Cmd Msg )
completeRun requestId result model =
    if model.backupState == Running requestId then
        ( { model | backupState = result }, Cmd.none )

    else if model.runState == Running requestId then
        ( { model | runState = result }, Cmd.none )

    else
        ( model, Cmd.none )


handleInbound : JsInbound -> Model -> ( Model, Cmd Msg )
handleInbound inbound model =
    case inbound of
        InboundWasmReady info ->
            ( { model | wasmState = WasmReady info }, Cmd.none )

        InboundWasmFailed errMsg ->
            let
                failed : RunState -> RunState
                failed state =
                    case state of
                        Running _ ->
                            RunError { invocation = "antt.wasm", message = errMsg }

                        _ ->
                            state
            in
            ( { model | wasmState = WasmLoadError errMsg, runState = failed model.runState, backupState = failed model.backupState }, Cmd.none )

        InboundRunFinished payload ->
            completeRun payload.requestId (Finished payload.result) model

        InboundRunFailed payload ->
            completeRun payload.requestId (RunError { invocation = payload.invocation, message = payload.message }) model

        InboundBenchDone result ->
            ( { model | benchState = BenchDone result }, Cmd.none )

        InboundBenchFailed errMsg ->
            ( { model | benchState = BenchError errMsg }, Cmd.none )

        InboundUrlChanged search ->
            let
                parsed : { tab : Tab, preset : Maybe PresetId }
                parsed =
                    parseSearch search

                nextSourceAndPreset : { source : String, activePreset : Maybe PresetId, runState : RunState }
                nextSourceAndPreset =
                    case parsed.preset of
                        Just pid ->
                            let
                                p : Preset
                                p =
                                    Presets.findPreset pid
                            in
                            { source = p.source, activePreset = Just pid, runState = NotRunYet }

                        Nothing ->
                            { source = model.source, activePreset = model.activePreset, runState = model.runState }
            in
            ( { model
                | activeTab = parsed.tab
                , source = nextSourceAndPreset.source
                , activePreset = nextSourceAndPreset.activePreset
                , runState = nextSourceAndPreset.runState
              }
            , Cmd.none
            )


sendPreloadWasm : Cmd Msg
sendPreloadWasm =
    toJs
        (Encode.object
            [ ( "tag", Encode.string "PreloadWasm" ) ]
        )


sendRunAdlerBench : Cmd Msg
sendRunAdlerBench =
    toJs
        (Encode.object
            [ ( "tag", Encode.string "RunAdlerBench" ) ]
        )


sendRunAnTT : Int -> AnTTCommand -> String -> Cmd Msg
sendRunAnTT requestId cmd source =
    toJs
        (Encode.object
            [ ( "tag", Encode.string "RunAnTT" )
            , ( "payload"
              , Encode.object
                    [ ( "requestId", Encode.int requestId )
                    , ( "command", Encode.string (commandToArg cmd) )
                    , ( "source", Encode.string source )
                    ]
              )
            ]
        )


sendPushUrl : Tab -> Maybe PresetId -> Cmd Msg
sendPushUrl tab maybePreset =
    toJs
        (Encode.object
            [ ( "tag", Encode.string "PushUrl" )
            , ( "payload"
              , Encode.object
                    [ ( "search", Encode.string (routeSearch tab maybePreset) )
                    , ( "title", Encode.string (routeTitle tab) )
                    ]
              )
            ]
        )


view : Model -> Html Msg
view model =
    div [ Attr.class "app-shell" ]
        [ viewHeader model
        , main_ [ Attr.class "app-main" ]
            [ case model.activeTab of
                IntroTab ->
                    ViewIntro.view model

                DevlogTab ->
                    ViewDevlog.viewDevlog model

                PlaygroundTab ->
                    ViewPlayground.viewPlayground model

                ArchitectureTab ->
                    ViewDevlog.viewArchitecture model
            ]
        , viewFooter
        ]


viewHeader : Model -> Html Msg
viewHeader model =
    header [ Attr.class "top-header" ]
        [ div [ Attr.class "brand-block" ]
            [ h1 [ Attr.class "brand-title" ] [ text "Rattle" ]
            , a [ Attr.class "brand-kicker", Attr.href "https://github.com/anthropics/rattle" ] [ text "A fork of Anthropic’s Rattle" ]
            ]
        , nav [ Attr.class "top-nav", Attr.attribute "aria-label" "Primary sections" ]
            (List.map (viewTabLink model.activeTab model.activePreset) allTabs)
        ]


viewTabLink : Tab -> Maybe PresetId -> Tab -> Html Msg
viewTabLink activeTab activePreset tab =
    let
        isCurrent : Bool
        isCurrent =
            activeTab == tab

        labelText : String
        labelText =
            case tab of
                IntroTab ->
                    "Start"

                DevlogTab ->
                    "Project log"

                PlaygroundTab ->
                    "Playground"

                ArchitectureTab ->
                    "Trust"

        hrefVal : String
        hrefVal =
            routeSearch tab
                (if tab == PlaygroundTab then
                    activePreset

                 else
                    Nothing
                )
    in
    a
        [ Attr.href hrefVal
        , Attr.class
            (if isCurrent then
                "nav-link nav-link-active"

             else
                "nav-link"
            )
        , Attr.attribute "aria-current"
            (if isCurrent then
                "page"

             else
                "false"
            )
        , onUnmodifiedClick (SelectTab tab)
        ]
        [ text labelText ]


onUnmodifiedClick : Msg -> Html.Attribute Msg
onUnmodifiedClick msg =
    Events.custom "click"
        (JsonDecode.map4
            (\ctrl meta shift alt ->
                if ctrl || meta || shift || alt then
                    JsonDecode.fail "allow native browser navigation for modified click"

                else
                    JsonDecode.succeed { message = msg, stopPropagation = False, preventDefault = True }
            )
            (JsonDecode.field "ctrlKey" JsonDecode.bool)
            (JsonDecode.field "metaKey" JsonDecode.bool)
            (JsonDecode.field "shiftKey" JsonDecode.bool)
            (JsonDecode.field "altKey" JsonDecode.bool)
            |> JsonDecode.andThen identity
        )


viewFooter : Html Msg
viewFooter =
    footer [ Attr.class "site-footer" ]
        [ p [ Attr.class "footer-line" ]
            [ text "Built 100% offline in Nix with Elm 0.19.1 + real "
            , a [ Attr.href "https://github.com/pmarreck/rattle", Attr.class "footer-link" ] [ text "pmarreck/rattle" ]
            , text " ("
            , a [ Attr.href "https://github.com/pmarreck/rattle/blob/main/FORK_LICENSE.md", Attr.class "footer-link" ] [ text "AGPL-3.0-only" ]
            , text " fork additions over Apache-2.0 upstream)."
            ]
        , p [ Attr.class "footer-credits" ]
            [ a [ Attr.href "https://usgraphics.com/products/berkeley-mono", Attr.class "footer-link" ] [ text "Berkeley Mono" ]
            , text " by U.S. Graphics Company · Output palette adapted from "
            , a [ Attr.href "https://github.com/mbadolato/iTerm2-Color-Schemes/blob/master/ghostty/Cobalt2", Attr.class "footer-link" ] [ text "Cobalt2 theme" ]
            ]
        ]
