module ViewIntro exposing (view)

{-| A small round trip, checked in the same worker as the playground.
-}

import Html exposing (Html, a, button, code, details, div, h2, h3, p, pre, section, span, strong, summary, text)
import Html.Attributes as Attr
import Html.Events as Events
import Model exposing (BackupMode(..), Model, Msg(..), PresetId(..), RunResult, RunState(..), Tab(..), WasmState(..), routeSearch)
import Presets


view : Model -> Html Msg
view model =
    let
        busy : Bool
        busy =
            case model.backupState of
                Running _ ->
                    True

                _ ->
                    False

        fixed : Bool
        fixed =
            model.backupMode == Fixed
    in
    div [ Attr.class "intro" ]
        [ div [ Attr.class "intro-stage" ]
            [ section [ Attr.class "intro-lead" ]
                [ p [ Attr.class "intro-label" ] [ text "A promise you can check" ]
                , h2 [] [ text "Will your backup restore ", span [] [ text "every byte?" ] ]
                , p []
                    [ text "A backup can pass its tests and still lose data. With the Rattle programming language you can require a proof that "
                    , strong [] [ text "every file comes back unchanged" ]
                    , text " before you ship."
                    ]
                , p []
                    [ text "The original skips zero bytes. A test with "
                    , code [] [ text "01 02" ]
                    , text " passes. Add one zero and a byte goes missing."
                    ]
                ]
            , section [ Attr.classList [ ( "roundtrip", True ), ( "repaired", fixed ) ], Attr.attribute "aria-label" "Backup example" ]
                [ div [ Attr.class "sample-title" ]
                    [ h3 []
                        [ text
                            (if fixed then
                                "Fixed version"

                             else
                                "Original version"
                            )
                        ]
                    , span [] [ text "Example · 3 bytes" ]
                    ]
                , div [ Attr.class "byte-diagram" ]
                    [ bytes "Original" [ "01", "00", "02" ]
                    , bytes "Saved"
                        (if fixed then
                            [ "01", "00", "00", "02" ]

                         else
                            [ "01", "02" ]
                        )
                    , bytes "Restored"
                        (if fixed then
                            [ "01", "00", "02" ]

                         else
                            [ "01", "02" ]
                        )
                    ]
                , p [ Attr.class "example-explained" ]
                    [ text
                        (if fixed then
                            "The fix saves each zero twice. Restore reads the pair as one zero."

                         else
                            "Two different files now look identical. Restore can’t tell which one you saved."
                        )
                    ]
                , div [ Attr.class "proof-actions" ]
                    [ checkButton busy Original "Check original"
                    , checkButton busy Fixed "Check the fix"
                    ]
                , div [ Attr.class "backup-status", Attr.attribute "role" "status" ] [ status model ]
                , case model.backupState of
                    Finished result ->
                        details [ Attr.class "checker-transcript" ]
                            [ summary [] [ text ("Checker output · exit " ++ String.fromInt result.exitCode ++ " · " ++ String.fromInt result.elapsedMs ++ " ms") ]
                            , pre [] [ text (result.invocation ++ "\n" ++ result.stdout ++ result.stderr) ]
                            ]

                    _ ->
                        text ""
                ]
            ]
        , section [ Attr.class "proof-notes" ]
            [ h3 [] [ text "How can it cover every file?" ]
            , p [] [ text "Start with an empty file. If the rest of a file comes back intact, does putting one byte in front still work? Check both cases, zero and any other byte. That argument works for any finite length." ]
            , p []
                [ text "This runs AnTT, Rattle’s proof checker, on a small model of saving and restoring bytes. It says nothing about a real backup drive, a compressor or a damaged file. "
                , a [ Attr.href (routeSearch ArchitectureTab Nothing) ] [ text "What we trust" ]
                ]
            , details []
                [ summary [] [ text "See the exact proof for this version" ]
                , a [ Attr.href (routeSearch PlaygroundTab (Just (BackupPreset model.backupMode))), Attr.target "_blank", Attr.rel "noopener" ] [ text "Edit in the playground ↗" ]
                , pre [] [ code [] [ text (Presets.findPreset (BackupPreset model.backupMode)).source ] ]
                ]
            ]
        ]


bytes : String -> List String -> Html Msg
bytes label values =
    div [ Attr.class "byte-row" ]
        [ span [] [ text label ]
        , div [ Attr.class "byte-values" ]
            (List.map (\value -> code [ Attr.classList [ ( "zero-byte", value == "00" ) ] ] [ text value ]) values)
        ]


checkButton : Bool -> BackupMode -> String -> Html Msg
checkButton busy mode title =
    button [ Attr.type_ "button", Attr.disabled busy, Events.onClick (CheckBackup mode) ] [ text title ]


status : Model -> Html Msg
status model =
    case model.backupState of
        NotRunYet ->
            text "Run the proof checker in your browser (about 17 MiB)."

        Running _ ->
            case model.wasmState of
                WasmLoading ->
                    text "Loading AnTT (about 17 MiB)…"

                _ ->
                    text "Checking the proof…"

        RunError failure ->
            text ("Couldn’t run AnTT. " ++ failure.message ++ " Try again.")

        Finished result ->
            verdict model.backupMode result


verdict : BackupMode -> RunResult -> Html Msg
verdict mode result =
    case ( mode, result.exitCode ) of
        ( Original, 1 ) ->
            let
                diagnostics : String
                diagnostics =
                    result.stdout ++ "\n" ++ result.stderr
            in
            if String.contains "in `round_trip`" diagnostics && String.contains "in `middle_byte`" diagnostics then
                strong [ Attr.class "proof-refused" ] [ text "Proof rejected. The three-byte file loses a zero. Try the fix to check the same promise again." ]

            else
                text "AnTT rejected the source. See the checker output for the reason."

        ( Fixed, 0 ) ->
            strong [ Attr.class "proof-accepted" ] [ text "Proof accepted. Every finite file in this model comes back unchanged." ]

        ( _, 3 ) ->
            text "AnTT reached a limit. No verdict."

        _ ->
            text "Unexpected result. See the checker output before drawing a conclusion."
