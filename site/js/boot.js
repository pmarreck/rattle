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
  const workerUrl = new URL("js/wasi-worker.js", baseUrl).toString();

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
