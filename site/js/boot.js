// Thin Elm bootstrap and tagged port adapter for the Rattle Show-and-Tell devlog.
// Copyright 2026 Peter Marreck / Mecha LLC
// SPDX-License-Identifier: AGPL-3.0-only

(function () {
  "use strict";

  const mount = document.getElementById("app");
  if (!mount || !window.Elm || !window.Elm.Main) {
    return;
  }

  const baseUrl = new URL(".", window.location.href);
  const wasmUrl = new URL("wasm/antt.wasm.gz", baseUrl).toString();
  const benchWasmUrl = new URL("wasm/adler32_bench.wasm", baseUrl).toString();
  const workerUrl = new URL("js/wasi-worker.js", baseUrl).toString();
  let benchInstancePromise = null;

  function loadBenchInstance() {
    if (!benchInstancePromise) {
      benchInstancePromise = fetch(benchWasmUrl)
        .then(function (resp) {
          if (!resp.ok) throw new Error("HTTP " + resp.status + " fetching " + benchWasmUrl);
          return resp.arrayBuffer();
        })
        .then(function (buf) {
          return WebAssembly.instantiate(buf);
        })
        .then(function (res) {
          return res.instance;
        })
        .catch(function (err) {
          benchInstancePromise = null;
          throw err;
        });
    }
    return benchInstancePromise;
  }

  function runAdlerBench() {
    loadBenchInstance()
      .then(function (inst) {
        const exports = inst.exports;
        const mem = new Uint8Array(exports.memory.buffer);
        const wikiBytes = [0x57, 0x69, 0x6b, 0x69, 0x70, 0x65, 0x64, 0x69, 0x61];
        for (let i = 0; i < wikiBytes.length; i++) mem[i] = wikiBytes[i];
        const w1 = exports.adler32_checked(0, 9, 9, 65536, 1024) >>> 0;
        const w2 = exports.adler32_bce(0, 9) >>> 0;
        let oobTrapped = false;
        try {
          exports.adler32_checked(0, 9, 8, 65536, 1024);
        } catch (_trap) {
          oobTrapped = true;
        }
        const N = 262144;
        for (let i = 0; i < N; i++) mem[i] = (i * 31 + 17) & 0xff;
        for (let r = 0; r < 12; r++) {
          exports.adler32_checked(0, N, N, 65536, 1024);
          exports.adler32_bce(0, N);
        }
        const ITERS = 128;
        const t0 = performance.now();
        let c1 = 0;
        for (let r = 0; r < ITERS; r++) c1 = exports.adler32_checked(0, N, N, 65536, 1024) >>> 0;
        const t1 = performance.now();
        let c2 = 0;
        for (let r = 0; r < ITERS; r++) c2 = exports.adler32_bce(0, N) >>> 0;
        const t2 = performance.now();
        const checkedMs = Math.max(0.1, t1 - t0);
        const bceMs = Math.max(0.1, t2 - t1);
        const totalMB = (N * ITERS) / (1024 * 1024);
        const checkedMBs = Math.round(totalMB / (checkedMs / 1000));
        const bceMBs = Math.round(totalMB / (bceMs / 1000));
        const speedupX100 = Math.round((checkedMs / bceMs) * 100);
        const hex = function (u) {
          return "0x" + (u >>> 0).toString(16).toUpperCase().padStart(8, "0");
        };
        if (app.ports && app.ports.fromJs) {
          app.ports.fromJs.send({
            tag: "BenchDone",
            payload: {
              wikiHex: hex(w1),
              bufHex: hex(c1),
              checksumMatch: w1 === 0x11e60398 && w2 === 0x11e60398 && c1 === c2,
              oobTrapped: oobTrapped,
              checkedMsX10: Math.round(checkedMs * 10),
              bceMsX10: Math.round(bceMs * 10),
              checkedMBs: checkedMBs,
              bceMBs: bceMBs,
              speedupX100: speedupX100,
              totalMiB: Math.round(totalMB),
            },
          });
        }
      })
      .catch(function (err) {
        if (app.ports && app.ports.fromJs) {
          app.ports.fromJs.send({
            tag: "BenchFailed",
            payload: { message: err instanceof Error ? err.message : String(err) },
          });
        }
      });
  }

  const app = window.Elm.Main.init({
    node: mount,
    flags: {
      search: window.location.search || "",
      wasmUrl: wasmUrl,
    },
  });

  let worker = null;

  function ensureWorker() {
    if (worker) return worker;
    try {
      worker = new Worker(workerUrl);
      worker.onmessage = function (ev) {
        if (app.ports && app.ports.fromJs) {
          app.ports.fromJs.send(ev.data);
        }
      };
      worker.onerror = function (err) {
        if (app.ports && app.ports.fromJs) {
          app.ports.fromJs.send({
            tag: "WasmLoadFailed",
            payload: { message: err && err.message ? err.message : "Web Worker crashed" },
          });
        }
      };
      return worker;
    } catch (err) {
      if (app.ports && app.ports.fromJs) {
        app.ports.fromJs.send({
          tag: "WasmLoadFailed",
          payload: { message: err instanceof Error ? err.message : String(err) },
        });
      }
      return null;
    }
  }

  if (app.ports && app.ports.toJs) {
    app.ports.toJs.subscribe(function (msg) {
      if (!msg || typeof msg.tag !== "string") return;

      if (msg.tag === "PreloadWasm") {
        const w = ensureWorker();
        if (w) {
          w.postMessage({ tag: "Preload", wasmUrl: wasmUrl });
        }
      } else if (msg.tag === "RunAnTT") {
        const w = ensureWorker();
        if (w) {
          w.postMessage({
            tag: "RunAnTT",
            requestId: msg.payload.requestId,
            wasmUrl: wasmUrl,
            command: msg.payload.command,
            source: msg.payload.source,
          });
        }
      } else if (msg.tag === "RunAdlerBench") {
        runAdlerBench();
      } else if (msg.tag === "PushUrl") {
        const nextSearch = msg.payload.search || "";
        const nextUrl = window.location.pathname + nextSearch + window.location.hash;
        if (window.location.search !== nextSearch) {
          window.history.pushState(null, "", nextUrl);
        }
        if (msg.payload.title) {
          document.title = msg.payload.title;
        }
      }
    });
  }

  window.addEventListener("popstate", function () {
    if (app.ports && app.ports.fromJs) {
      app.ports.fromJs.send({
        tag: "UrlChanged",
        payload: { search: window.location.search || "" },
      });
    }
  });

  window.addEventListener("beforeunload", function () {
    if (worker) {
      worker.terminate();
      worker = null;
    }
  });
})();
