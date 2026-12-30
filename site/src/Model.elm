module Model exposing
    ( AdlerBenchResult
    , AnTTCommand(..)
    , BackupMode(..)
    , BenchState(..)
    , CostDemo
    , DayEntry
    , DevlogHighlight
    , JsInbound(..)
    , Model
    , Msg(..)
    , Preset
    , PresetId(..)
    , ProofLayer
    , ProofLayerId(..)
    , RunResult
    , RunState(..)
    , Tab(..)
    , WasmState(..)
    , allCommands
    , allProofLayerIds
    , allTabs
    , commandToArg
    , commandToLabel
    , parseSearch
    , routeSearch
    , routeTitle
    , verdictWord
    )

{-| Domain types and URL route codecs for the Rattle Show-and-Tell devlog.
-}


type Tab
    = IntroTab
    | DevlogTab
    | PlaygroundTab
    | ArchitectureTab


type BackupMode
    = Original
    | Fixed


type PresetId
    = CostPassPreset
    | CostFailPreset
    | ConstantSpacePreset
    | GrowingSpacePreset
    | BoolInvolPreset
    | BoundsElimPreset
    | BackupPreset BackupMode


type AnTTCommand
    = CheckCmd
    | ReportCmd
    | PrintCmd
    | FmtCmd


type ProofLayerId
    = FrontendLayer
    | MirLayer
    | X64Layer
    | Arm64Layer
    | KernelLayer


type WasmState
    = WasmIdle
    | WasmLoading
    | WasmReady { wasmBytes : Int, loadMs : Int }
    | WasmLoadError String


type alias RunResult =
    { invocation : String
    , exitCode : Int
    , stdout : String
    , stderr : String
    , elapsedMs : Int
    }


type RunState
    = NotRunYet
    | Running Int
    | Finished RunResult
    | RunError { invocation : String, message : String }


type alias Preset =
    { id : PresetId
    , slug : String
    , label : String
    , expectsPass : Bool
    , summary : String
    , source : String
    }


type alias CostDemo =
    { stepA : Int
    , stepB : Int
    , budget : Int
    }


type alias DevlogHighlight =
    { commit : String
    , badge : String
    , title : String
    , summary : String
    , proofDetail : String
    , controlNote : String
    }


type alias DayEntry =
    { dayNumber : Int
    , dateLabel : String
    , headline : String
    , intro : String
    , highlights : List DevlogHighlight
    }


type alias ProofLayer =
    { id : ProofLayerId
    , title : String
    , subtitle : String
    , status : String
    , metrics : List ( String, String )
    , explanation : String
    , honestGap : String
    }


type alias AdlerBenchResult =
    { wikiHex : String
    , bufHex : String
    , checksumMatch : Bool
    , oobTrapped : Bool
    , checkedMsX10 : Int
    , bceMsX10 : Int
    , checkedMBs : Int
    , bceMBs : Int
    , speedupX100 : Int
    , totalMiB : Int
    }


type BenchState
    = BenchIdle
    | BenchRunning
    | BenchDone AdlerBenchResult
    | BenchError String


type JsInbound
    = InboundWasmReady { wasmBytes : Int, loadMs : Int }
    | InboundWasmFailed String
    | InboundRunFinished { requestId : Int, result : RunResult }
    | InboundRunFailed { requestId : Int, invocation : String, message : String }
    | InboundBenchDone AdlerBenchResult
    | InboundBenchFailed String
    | InboundUrlChanged String


type alias Model =
    { activeTab : Tab
    , selectedDay : Int
    , selectedLayer : ProofLayerId
    , activePreset : Maybe PresetId
    , command : AnTTCommand
    , source : String
    , wasmUrl : String
    , wasmState : WasmState
    , backupState : RunState
    , backupMode : BackupMode
    , runState : RunState
    , benchState : BenchState
    , nextRequestId : Int
    , costDemo : CostDemo
    , decodeWarning : Maybe String
    }


type Msg
    = SelectTab Tab
    | SelectDay Int
    | SelectLayer ProofLayerId
    | SelectPreset PresetId
    | LaunchPresetInWasm PresetId
    | UpdateSource String
    | RunPlayground AnTTCommand
    | CheckBackup BackupMode
    | ShowOutput
    | OutputFocused
    | RunAdlerBenchClicked
    | PreloadWasmClicked
    | AdjustStepA Int
    | AdjustStepB Int
    | AdjustBudget Int
    | ProveCostDemoInWasm
    | ReceivedFromJs (Result String JsInbound)


allTabs : List Tab
allTabs =
    [ IntroTab, PlaygroundTab, DevlogTab, ArchitectureTab ]


allCommands : List AnTTCommand
allCommands =
    [ CheckCmd, ReportCmd, PrintCmd, FmtCmd ]


allProofLayerIds : List ProofLayerId
allProofLayerIds =
    [ FrontendLayer, MirLayer, X64Layer, Arm64Layer, KernelLayer ]


tabToSlug : Tab -> String
tabToSlug tab =
    case tab of
        IntroTab ->
            "intro"

        DevlogTab ->
            "devlog"

        PlaygroundTab ->
            "playground"

        ArchitectureTab ->
            "architecture"


commandToArg : AnTTCommand -> String
commandToArg cmd =
    case cmd of
        CheckCmd ->
            "check"

        ReportCmd ->
            "report"

        PrintCmd ->
            "print"

        FmtCmd ->
            "fmt"


commandToLabel : AnTTCommand -> String
commandToLabel cmd =
    case cmd of
        CheckCmd ->
            "antt check"

        ReportCmd ->
            "antt report (JSON)"

        PrintCmd ->
            "antt print (core)"

        FmtCmd ->
            "antt fmt --stdout"


{-| What an exit code says about the text. Only `check` gives a verdict on its proofs, with 0 or 1.
With 3 it met a limit and could not tell, and with 2 it was called incorrectly.
-}
verdictWord : AnTTCommand -> Int -> String
verdictWord cmd exitCode =
    case ( cmd, exitCode ) of
        ( CheckCmd, 0 ) ->
            "ACCEPTED"

        ( CheckCmd, 1 ) ->
            "REJECTED"

        ( CheckCmd, 3 ) ->
            "INCONCLUSIVE"

        ( ReportCmd, 0 ) ->
            "REPORT · not a verdict"

        ( PrintCmd, 0 ) ->
            "PRINTED · not a verdict"

        ( FmtCmd, 0 ) ->
            "FORMATTED · not checked"

        _ ->
            "COMMAND FAILED"


routeSearch : Tab -> Maybe PresetId -> String
routeSearch tab maybePreset =
    let
        tabParam : String
        tabParam =
            "tab=" ++ tabToSlug tab
    in
    case ( tab, maybePreset ) of
        ( PlaygroundTab, Just presetId ) ->
            "?" ++ tabParam ++ "&preset=" ++ presetIdToSlug presetId

        _ ->
            "?" ++ tabParam


routeTitle : Tab -> String
routeTitle tab =
    case tab of
        IntroTab ->
            "Will your backup restore every byte? · Rattle fork"

        DevlogTab ->
            "Project log · Rattle fork"

        PlaygroundTab ->
            "Live AnTT WASM Playground — Rattle Fork"

        ArchitectureTab ->
            "Proof Pyramid & TCB — Rattle Fork"


presetIdToSlug : PresetId -> String
presetIdToSlug presetId =
    case presetId of
        CostPassPreset ->
            "cost-pass"

        CostFailPreset ->
            "cost-fail"

        ConstantSpacePreset ->
            "constant-space"

        GrowingSpacePreset ->
            "growing-space"

        BoolInvolPreset ->
            "bool-invol"

        BackupPreset Original ->
            "backup-original"

        BackupPreset Fixed ->
            "backup-fixed"

        BoundsElimPreset ->
            "bounds-elim"


slugToPresetId : String -> Maybe PresetId
slugToPresetId slug =
    case slug of
        "cost-pass" ->
            Just CostPassPreset

        "cost-fail" ->
            Just CostFailPreset

        -- Keep previously shared playground links working.
        "zlib-bounded-pass" ->
            Just ConstantSpacePreset

        "zlib-space-fail" ->
            Just GrowingSpacePreset

        "constant-space" ->
            Just ConstantSpacePreset

        "growing-space" ->
            Just GrowingSpacePreset

        "bool-invol" ->
            Just BoolInvolPreset

        "backup-original" ->
            Just (BackupPreset Original)

        "backup-fixed" ->
            Just (BackupPreset Fixed)

        "bounds-elim" ->
            Just BoundsElimPreset

        _ ->
            Nothing


parseSearch : String -> { tab : Tab, preset : Maybe PresetId }
parseSearch rawSearch =
    let
        trimmed : String
        trimmed =
            if String.startsWith "?" rawSearch then
                String.dropLeft 1 rawSearch

            else
                rawSearch

        pairs : List ( String, String )
        pairs =
            trimmed
                |> String.split "&"
                |> List.filterMap splitPair

        findKey : String -> Maybe String
        findKey key =
            pairs
                |> List.filterMap
                    (\( k, v ) ->
                        if k == key then
                            Just v

                        else
                            Nothing
                    )
                |> List.head

        tab : Tab
        tab =
            case findKey "tab" of
                Just "playground" ->
                    PlaygroundTab

                Just "architecture" ->
                    ArchitectureTab

                Just "devlog" ->
                    DevlogTab

                _ ->
                    IntroTab

        preset : Maybe PresetId
        preset =
            findKey "preset" |> Maybe.andThen slugToPresetId
    in
    { tab = tab, preset = preset }


splitPair : String -> Maybe ( String, String )
splitPair segment =
    case String.split "=" segment of
        [ k, v ] ->
            if String.isEmpty k then
                Nothing

            else
                Just ( k, v )

        _ ->
            Nothing
