module Decode exposing
    ( Flags
    , decodeFlags
    , decodeJsInbound
    )

{-| Strict JSON decoders for flags and inbound Web Worker messages.
Avoids `Json.Decode.maybe` so malformed payloads always surface explicitly.
-}

import Json.Decode as Decode exposing (Decoder)
import Model exposing (AdlerBenchResult, JsInbound(..), RunResult)


type alias Flags =
    { search : String
    , wasmUrl : String
    }


decodeFlags : Decode.Value -> Result String Flags
decodeFlags value =
    Decode.decodeValue flagsDecoder value
        |> Result.mapError Decode.errorToString


flagsDecoder : Decoder Flags
flagsDecoder =
    Decode.map2 Flags
        (Decode.field "search" Decode.string)
        (Decode.field "wasmUrl" Decode.string)


decodeJsInbound : Decode.Value -> Result String JsInbound
decodeJsInbound value =
    Decode.decodeValue inboundDecoder value
        |> Result.mapError Decode.errorToString


inboundDecoder : Decoder JsInbound
inboundDecoder =
    Decode.field "tag" Decode.string
        |> Decode.andThen decodeByTag


decodeByTag : String -> Decoder JsInbound
decodeByTag tag =
    case tag of
        "WasmReady" ->
            Decode.field "payload"
                (Decode.map2 (\bytes ms -> InboundWasmReady { wasmBytes = bytes, loadMs = ms })
                    (Decode.field "wasmBytes" Decode.int)
                    (Decode.field "loadMs" Decode.int)
                )

        "WasmLoadFailed" ->
            Decode.field "payload"
                (Decode.field "message" Decode.string |> Decode.map InboundWasmFailed)

        "RunFinished" ->
            Decode.field "payload"
                (Decode.map2 (\reqId res -> InboundRunFinished { requestId = reqId, result = res })
                    (Decode.field "requestId" Decode.int)
                    runResultDecoder
                )

        "RunFailed" ->
            Decode.field "payload"
                (Decode.map3
                    (\reqId inv msg ->
                        InboundRunFailed { requestId = reqId, invocation = inv, message = msg }
                    )
                    (Decode.field "requestId" Decode.int)
                    (Decode.field "invocation" Decode.string)
                    (Decode.field "message" Decode.string)
                )

        "BenchDone" ->
            Decode.field "payload" adlerBenchResultDecoder
                |> Decode.map InboundBenchDone

        "BenchFailed" ->
            Decode.field "payload"
                (Decode.field "message" Decode.string |> Decode.map InboundBenchFailed)

        "UrlChanged" ->
            Decode.field "payload"
                (Decode.field "search" Decode.string |> Decode.map InboundUrlChanged)

        other ->
            Decode.fail ("Unknown inbound message tag: " ++ other)


adlerBenchResultDecoder : Decoder AdlerBenchResult
adlerBenchResultDecoder =
    Decode.map8
        (\wikiHex bufHex checksumMatch oobTrapped checkedMsX10 bceMsX10 checkedMBs bceMBs ->
            \speedupX100 totalMiB ->
                { wikiHex = wikiHex
                , bufHex = bufHex
                , checksumMatch = checksumMatch
                , oobTrapped = oobTrapped
                , checkedMsX10 = checkedMsX10
                , bceMsX10 = bceMsX10
                , checkedMBs = checkedMBs
                , bceMBs = bceMBs
                , speedupX100 = speedupX100
                , totalMiB = totalMiB
                }
        )
        (Decode.field "wikiHex" Decode.string)
        (Decode.field "bufHex" Decode.string)
        (Decode.field "checksumMatch" Decode.bool)
        (Decode.field "oobTrapped" Decode.bool)
        (Decode.field "checkedMsX10" Decode.int)
        (Decode.field "bceMsX10" Decode.int)
        (Decode.field "checkedMBs" Decode.int)
        (Decode.field "bceMBs" Decode.int)
        |> Decode.andThen
            (\build ->
                Decode.map2 build
                    (Decode.field "speedupX100" Decode.int)
                    (Decode.field "totalMiB" Decode.int)
            )


runResultDecoder : Decoder RunResult
runResultDecoder =
    Decode.map5 RunResult
        (Decode.field "invocation" Decode.string)
        (Decode.field "exitCode" Decode.int)
        (Decode.field "stdout" Decode.string)
        (Decode.field "stderr" Decode.string)
        (Decode.field "elapsedMs" Decode.int)
