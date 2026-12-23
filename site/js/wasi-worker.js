// Browser Web Worker running real antt.wasm (compiled from AnTT to wasm32-wasip1)
// via a zero-dependency in-memory WASI snapshot_preview1 virtual filesystem.
// Copyright 2026 Peter Marreck / Mecha LLC
// SPDX-License-Identifier: AGPL-3.0-only

const ERRNO = {
  SUCCESS: 0,
  BADF: 8,
  EXIST: 20,
  INVAL: 28,
  ISDIR: 31,
  NOENT: 44,
  NOSYS: 52,
  NOTDIR: 54,
  NOTEMPTY: 55,
  SPIPE: 70,
};

const FILETYPE = {
  UNKNOWN: 0,
  CHARACTER_DEVICE: 2,
  DIRECTORY: 3,
  REGULAR_FILE: 4,
};

const OFLAGS = {
  CREAT: 1,
  DIRECTORY: 2,
  EXCL: 4,
  TRUNC: 8,
};

const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder("utf-8", { fatal: false });
let nextIno = 10n;

class WasiExit extends Error {
  constructor(code) {
    super("WASI proc_exit(" + code + ")");
    this.code = code;
  }
}

function makeDir(name) {
  return {
    type: FILETYPE.DIRECTORY,
    name,
    entries: new Map(),
    ino: nextIno++,
    mtime: BigInt(Date.now()) * 1000000n,
  };
}

function makeFile(name, data) {
  const bytes = data instanceof Uint8Array ? new Uint8Array(data) : textEncoder.encode(String(data));
  return {
    type: FILETYPE.REGULAR_FILE,
    name,
    data: bytes,
    ino: nextIno++,
    mtime: BigInt(Date.now()) * 1000000n,
  };
}

function normalizeParts(relPath) {
  const parts = [];
  for (const raw of relPath.split("/")) {
    if (!raw || raw === ".") continue;
    if (raw === "..") {
      if (parts.length === 0) return null;
      parts.pop();
    } else {
      parts.push(raw);
    }
  }
  return parts;
}

function resolveNode(dirNode, relPath) {
  const parts = normalizeParts(relPath);
  if (!parts) return { err: ERRNO.NOENT };
  let cur = dirNode;
  for (const part of parts) {
    if (cur.type !== FILETYPE.DIRECTORY) return { err: ERRNO.NOTDIR };
    const next = cur.entries.get(part);
    if (!next) return { err: ERRNO.NOENT };
    cur = next;
  }
  return { node: cur };
}

function resolveParent(dirNode, relPath) {
  const parts = normalizeParts(relPath);
  if (!parts || parts.length === 0) return { err: ERRNO.INVAL };
  const leaf = parts.pop();
  let cur = dirNode;
  for (const part of parts) {
    if (cur.type !== FILETYPE.DIRECTORY) return { err: ERRNO.NOTDIR };
    const next = cur.entries.get(part);
    if (!next) return { err: ERRNO.NOENT };
    cur = next;
  }
  if (cur.type !== FILETYPE.DIRECTORY) return { err: ERRNO.NOTDIR };
  return { parent: cur, leaf };
}

function createVfs(initialFiles) {
  const root = makeDir("work");
  for (const [path, content] of Object.entries(initialFiles)) {
    const clean = path.replace(/^\/?work\/?/, "").replace(/^\/+/, "");
    const parts = normalizeParts(clean);
    if (!parts || parts.length === 0) continue;
    const leaf = parts.pop();
    let cur = root;
    for (const seg of parts) {
      let next = cur.entries.get(seg);
      if (!next) {
        next = makeDir(seg);
        cur.entries.set(seg, next);
      }
      cur = next;
    }
    cur.entries.set(leaf, makeFile(leaf, content));
  }
  return root;
}

function runWasi(compiledModule, args, files) {
  const root = createVfs(files);
  const stdoutChunks = [];
  const stderrChunks = [];
  const fds = new Map();
  fds.set(0, { kind: "stdin" });
  fds.set(1, { kind: "stdout" });
  fds.set(2, { kind: "stderr" });
  fds.set(3, { kind: "preopen", preopenPath: "/work", node: root, offset: 0 });
  let nextFd = 4;

  let memory = null;
  const view = () => new DataView(memory.buffer);
  const bytes = () => new Uint8Array(memory.buffer);
  const readStr = (ptr, len) => textDecoder.decode(bytes().subarray(ptr, ptr + len));

  const writeFilestat = (bufPtr, node) => {
    const dv = view();
    dv.setBigUint64(bufPtr + 0, 1n, true);
    dv.setBigUint64(bufPtr + 8, node.ino, true);
    dv.setUint8(bufPtr + 16, node.type);
    dv.setBigUint64(bufPtr + 24, 1n, true);
    const size = node.type === FILETYPE.REGULAR_FILE ? BigInt(node.data.length) : 0n;
    dv.setBigUint64(bufPtr + 32, size, true);
    dv.setBigUint64(bufPtr + 40, node.mtime, true);
    dv.setBigUint64(bufPtr + 48, node.mtime, true);
    dv.setBigUint64(bufPtr + 56, node.mtime, true);
  };

  const wasi = {
    args_sizes_get(argcPtr, argvBufSizePtr) {
      const dv = view();
      let total = 0;
      for (const a of args) total += textEncoder.encode(a).length + 1;
      dv.setUint32(argcPtr, args.length, true);
      dv.setUint32(argvBufSizePtr, total, true);
      return ERRNO.SUCCESS;
    },
    args_get(argvPtr, argvBufPtr) {
      const dv = view();
      const mem = bytes();
      let bufOff = argvBufPtr;
      for (let i = 0; i < args.length; i++) {
        dv.setUint32(argvPtr + i * 4, bufOff, true);
        const enc = textEncoder.encode(args[i]);
        mem.set(enc, bufOff);
        mem[bufOff + enc.length] = 0;
        bufOff += enc.length + 1;
      }
      return ERRNO.SUCCESS;
    },
    environ_sizes_get(countPtr, bufSizePtr) {
      const dv = view();
      dv.setUint32(countPtr, 0, true);
      dv.setUint32(bufSizePtr, 0, true);
      return ERRNO.SUCCESS;
    },
    environ_get() {
      return ERRNO.SUCCESS;
    },
    clock_time_get(clockId, _precision, timePtr) {
      const ns =
        clockId === 0
          ? BigInt(Date.now()) * 1000000n
          : BigInt(Math.floor(performance.now() * 1e6));
      view().setBigUint64(timePtr, ns, true);
      return ERRNO.SUCCESS;
    },
    random_get(bufPtr, bufLen) {
      const target = bytes().subarray(bufPtr, bufPtr + bufLen);
      for (let off = 0; off < target.length; off += 65536) {
        crypto.getRandomValues(target.subarray(off, Math.min(off + 65536, target.length)));
      }
      return ERRNO.SUCCESS;
    },
    proc_exit(code) {
      throw new WasiExit(code >>> 0);
    },
    sched_yield() {
      return ERRNO.SUCCESS;
    },
    poll_oneoff(_inPtr, _outPtr, _nsub, neventsPtr) {
      view().setUint32(neventsPtr, 0, true);
      return ERRNO.NOSYS;
    },
    fd_prestat_get(fd, bufPtr) {
      const entry = fds.get(fd);
      if (!entry || entry.kind !== "preopen") return ERRNO.BADF;
      const dv = view();
      dv.setUint8(bufPtr, 0);
      dv.setUint32(bufPtr + 4, textEncoder.encode(entry.preopenPath).length, true);
      return ERRNO.SUCCESS;
    },
    fd_prestat_dir_name(fd, pathPtr, pathLen) {
      const entry = fds.get(fd);
      if (!entry || entry.kind !== "preopen") return ERRNO.BADF;
      const enc = textEncoder.encode(entry.preopenPath);
      if (pathLen < enc.length) return ERRNO.INVAL;
      bytes().set(enc, pathPtr);
      return ERRNO.SUCCESS;
    },
    fd_fdstat_get(fd, statPtr) {
      const entry = fds.get(fd);
      if (!entry) return ERRNO.BADF;
      const dv = view();
      const ft = entry.node ? entry.node.type : FILETYPE.CHARACTER_DEVICE;
      dv.setUint8(statPtr + 0, ft);
      dv.setUint16(statPtr + 2, 0, true);
      dv.setBigUint64(statPtr + 8, 0xffffffffffffffffn, true);
      dv.setBigUint64(statPtr + 16, 0xffffffffffffffffn, true);
      return ERRNO.SUCCESS;
    },
    fd_fdstat_set_flags(fd) {
      return fds.has(fd) ? ERRNO.SUCCESS : ERRNO.BADF;
    },
    fd_filestat_get(fd, bufPtr) {
      const entry = fds.get(fd);
      if (!entry) return ERRNO.BADF;
      if (!entry.node) {
        const dv = view();
        for (let i = 0; i < 64; i += 8) dv.setBigUint64(bufPtr + i, 0n, true);
        dv.setUint8(bufPtr + 16, FILETYPE.CHARACTER_DEVICE);
        return ERRNO.SUCCESS;
      }
      writeFilestat(bufPtr, entry.node);
      return ERRNO.SUCCESS;
    },
    fd_close(fd) {
      if (!fds.has(fd)) return ERRNO.BADF;
      if (fd > 3) fds.delete(fd);
      return ERRNO.SUCCESS;
    },
    fd_read(fd, iovsPtr, iovsLen, nreadPtr) {
      const entry = fds.get(fd);
      if (!entry) return ERRNO.BADF;
      const dv = view();
      const mem = bytes();
      if (entry.kind === "stdin") {
        dv.setUint32(nreadPtr, 0, true);
        return ERRNO.SUCCESS;
      }
      if (!entry.node || entry.node.type !== FILETYPE.REGULAR_FILE) return ERRNO.ISDIR;
      let total = 0;
      for (let i = 0; i < iovsLen; i++) {
        const ptr = dv.getUint32(iovsPtr + i * 8, true);
        const len = dv.getUint32(iovsPtr + i * 8 + 4, true);
        const avail = Math.max(0, entry.node.data.length - entry.offset);
        const n = Math.min(len, avail);
        if (n > 0) {
          mem.set(entry.node.data.subarray(entry.offset, entry.offset + n), ptr);
          entry.offset += n;
          total += n;
        }
      }
      dv.setUint32(nreadPtr, total, true);
      return ERRNO.SUCCESS;
    },
    fd_write(fd, iovsPtr, iovsLen, nwrittenPtr) {
      const entry = fds.get(fd);
      if (!entry) return ERRNO.BADF;
      const dv = view();
      const mem = bytes();
      let total = 0;
      for (let i = 0; i < iovsLen; i++) {
        const ptr = dv.getUint32(iovsPtr + i * 8, true);
        const len = dv.getUint32(iovsPtr + i * 8 + 4, true);
        const chunk = mem.slice(ptr, ptr + len);
        if (entry.kind === "stdout") {
          stdoutChunks.push(chunk);
        } else if (entry.kind === "stderr") {
          stderrChunks.push(chunk);
        } else if (entry.node && entry.node.type === FILETYPE.REGULAR_FILE) {
          const end = entry.offset + chunk.length;
          if (end > entry.node.data.length) {
            const grown = new Uint8Array(end);
            grown.set(entry.node.data, 0);
            entry.node.data = grown;
          }
          entry.node.data.set(chunk, entry.offset);
          entry.offset = end;
          entry.node.mtime = BigInt(Date.now()) * 1000000n;
        } else {
          return ERRNO.BADF;
        }
        total += len;
      }
      dv.setUint32(nwrittenPtr, total, true);
      return ERRNO.SUCCESS;
    },
    fd_seek(fd, offsetBig, whence, newOffsetPtr) {
      const entry = fds.get(fd);
      if (!entry) return ERRNO.BADF;
      if (!entry.node || entry.node.type !== FILETYPE.REGULAR_FILE) return ERRNO.SPIPE;
      const off = Number(offsetBig);
      let next = entry.offset;
      if (whence === 0) next = off;
      else if (whence === 1) next = entry.offset + off;
      else if (whence === 2) next = entry.node.data.length + off;
      else return ERRNO.INVAL;
      if (next < 0) return ERRNO.INVAL;
      entry.offset = next;
      view().setBigUint64(newOffsetPtr, BigInt(next), true);
      return ERRNO.SUCCESS;
    },
    fd_readdir(fd, bufPtr, bufLen, cookieBig, bufUsedPtr) {
      const entry = fds.get(fd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.NOTDIR;
      const dv = view();
      const mem = bytes();
      const list = Array.from(entry.node.entries.values());
      const start = Number(cookieBig);
      let pos = 0;
      for (let i = start; i < list.length; i++) {
        const child = list[i];
        const nameBytes = textEncoder.encode(child.name);
        if (pos + 24 > bufLen) break;
        dv.setBigUint64(bufPtr + pos + 0, BigInt(i + 1), true);
        dv.setBigUint64(bufPtr + pos + 8, child.ino, true);
        dv.setUint32(bufPtr + pos + 16, nameBytes.length, true);
        dv.setUint8(bufPtr + pos + 20, child.type);
        pos += 24;
        const copyLen = Math.min(nameBytes.length, bufLen - pos);
        mem.set(nameBytes.subarray(0, copyLen), bufPtr + pos);
        pos += copyLen;
        if (copyLen < nameBytes.length) break;
      }
      dv.setUint32(bufUsedPtr, pos, true);
      return ERRNO.SUCCESS;
    },
    path_filestat_get(dirFd, _flags, pathPtr, pathLen, bufPtr) {
      const entry = fds.get(dirFd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.BADF;
      const res = resolveNode(entry.node, readStr(pathPtr, pathLen));
      if (res.err) return res.err;
      writeFilestat(bufPtr, res.node);
      return ERRNO.SUCCESS;
    },
    path_open(dirFd, _dirflags, pathPtr, pathLen, oflags, _rb, _ri, _ff, openedFdPtr) {
      const entry = fds.get(dirFd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.BADF;
      const rel = readStr(pathPtr, pathLen);
      const parts = normalizeParts(rel);
      if (!parts) return ERRNO.NOENT;
      if (parts.length === 0) {
        const fd = nextFd++;
        fds.set(fd, { kind: "node", node: entry.node, offset: 0 });
        view().setUint32(openedFdPtr, fd, true);
        return ERRNO.SUCCESS;
      }
      const pRes = resolveParent(entry.node, rel);
      if (pRes.err) return pRes.err;
      let node = pRes.parent.entries.get(pRes.leaf);
      if (node) {
        if ((oflags & OFLAGS.CREAT) && (oflags & OFLAGS.EXCL)) return ERRNO.EXIST;
        if ((oflags & OFLAGS.DIRECTORY) && node.type !== FILETYPE.DIRECTORY) return ERRNO.NOTDIR;
        if ((oflags & OFLAGS.TRUNC) && node.type === FILETYPE.REGULAR_FILE) node.data = new Uint8Array(0);
      } else {
        if (!(oflags & OFLAGS.CREAT)) return ERRNO.NOENT;
        if (oflags & OFLAGS.DIRECTORY) return ERRNO.INVAL;
        node = makeFile(pRes.leaf, new Uint8Array(0));
        pRes.parent.entries.set(pRes.leaf, node);
      }
      const fd = nextFd++;
      fds.set(fd, { kind: "node", node, offset: 0 });
      view().setUint32(openedFdPtr, fd, true);
      return ERRNO.SUCCESS;
    },
    path_create_directory(dirFd, pathPtr, pathLen) {
      const entry = fds.get(dirFd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.BADF;
      const pRes = resolveParent(entry.node, readStr(pathPtr, pathLen));
      if (pRes.err) return pRes.err;
      if (pRes.parent.entries.has(pRes.leaf)) return ERRNO.EXIST;
      pRes.parent.entries.set(pRes.leaf, makeDir(pRes.leaf));
      return ERRNO.SUCCESS;
    },
    path_unlink_file(dirFd, pathPtr, pathLen) {
      const entry = fds.get(dirFd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.BADF;
      const pRes = resolveParent(entry.node, readStr(pathPtr, pathLen));
      if (pRes.err) return pRes.err;
      const node = pRes.parent.entries.get(pRes.leaf);
      if (!node) return ERRNO.NOENT;
      if (node.type === FILETYPE.DIRECTORY) return ERRNO.ISDIR;
      pRes.parent.entries.delete(pRes.leaf);
      return ERRNO.SUCCESS;
    },
    path_remove_directory(dirFd, pathPtr, pathLen) {
      const entry = fds.get(dirFd);
      if (!entry || !entry.node || entry.node.type !== FILETYPE.DIRECTORY) return ERRNO.BADF;
      const pRes = resolveParent(entry.node, readStr(pathPtr, pathLen));
      if (pRes.err) return pRes.err;
      const node = pRes.parent.entries.get(pRes.leaf);
      if (!node) return ERRNO.NOENT;
      if (node.type !== FILETYPE.DIRECTORY) return ERRNO.NOTDIR;
      if (node.entries.size > 0) return ERRNO.NOTEMPTY;
      pRes.parent.entries.delete(pRes.leaf);
      return ERRNO.SUCCESS;
    },
    path_rename(oldFd, oldPtr, oldLen, newFd, newPtr, newLen) {
      const oDir = fds.get(oldFd);
      const nDir = fds.get(newFd);
      if (!oDir || !nDir || !oDir.node || !nDir.node) return ERRNO.BADF;
      const oRes = resolveParent(oDir.node, readStr(oldPtr, oldLen));
      if (oRes.err) return oRes.err;
      const nRes = resolveParent(nDir.node, readStr(newPtr, newLen));
      if (nRes.err) return nRes.err;
      const node = oRes.parent.entries.get(oRes.leaf);
      if (!node) return ERRNO.NOENT;
      oRes.parent.entries.delete(oRes.leaf);
      node.name = nRes.leaf;
      nRes.parent.entries.set(nRes.leaf, node);
      return ERRNO.SUCCESS;
    },
    path_link(oldFd, _oldFlags, oldPtr, oldLen, newFd, newPtr, newLen) {
      const oDir = fds.get(oldFd);
      const nDir = fds.get(newFd);
      if (!oDir || !nDir || !oDir.node || !nDir.node) return ERRNO.BADF;
      const oRes = resolveParent(oDir.node, readStr(oldPtr, oldLen));
      if (oRes.err) return oRes.err;
      const nRes = resolveParent(nDir.node, readStr(newPtr, newLen));
      if (nRes.err) return nRes.err;
      const node = oRes.parent.entries.get(oRes.leaf);
      if (!node) return ERRNO.NOENT;
      if (nRes.parent.entries.has(nRes.leaf)) return ERRNO.EXIST;
      nRes.parent.entries.set(nRes.leaf, node);
      return ERRNO.SUCCESS;
    },
    path_readlink() {
      return ERRNO.INVAL;
    },
  };

  const t0 = performance.now();
  const instance = new WebAssembly.Instance(compiledModule, { wasi_snapshot_preview1: wasi });
  memory = instance.exports.memory;
  let exitCode = 0;
  try {
    instance.exports._start();
  } catch (err) {
    if (err instanceof WasiExit) {
      exitCode = err.code;
    } else {
      throw err;
    }
  }
  const elapsedMs = Math.round(performance.now() - t0);
  const joinChunks = (chunks) => {
    const total = chunks.reduce((acc, c) => acc + c.length, 0);
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) {
      out.set(c, off);
      off += c.length;
    }
    return textDecoder.decode(out);
  };
  return { exitCode, stdout: joinChunks(stdoutChunks), stderr: joinChunks(stderrChunks), elapsedMs };
}

let anttModule = null;
let loadPromise = null;

async function ensureModule(wasmUrl) {
  if (anttModule) return anttModule;
  if (!loadPromise) {
    loadPromise = (async () => {
      const t0 = performance.now();
      const resp = await fetch(wasmUrl);
      if (!resp.ok) {
        throw new Error("HTTP " + resp.status + " while fetching " + wasmUrl);
      }
      let rawBytes;
      if (wasmUrl.endsWith(".gz")) {
        if (typeof DecompressionStream === "undefined") {
          throw new Error("Browser lacks DecompressionStream('gzip') needed to unpack antt.wasm.gz");
        }
        const ds = new DecompressionStream("gzip");
        const decompressed = new Response(resp.body.pipeThrough(ds));
        rawBytes = new Uint8Array(await decompressed.arrayBuffer());
      } else {
        rawBytes = new Uint8Array(await resp.arrayBuffer());
      }
      const mod = await WebAssembly.compile(rawBytes);
      anttModule = mod;
      const compileMs = Math.round(performance.now() - t0);
      self.postMessage({
        tag: "WasmReady",
        payload: { wasmBytes: rawBytes.byteLength, loadMs: compileMs },
      });
      return mod;
    })().catch((err) => {
      loadPromise = null;
      throw err;
    });
  }
  return loadPromise;
}

self.onmessage = async (event) => {
  const msg = event.data;
  if (!msg || typeof msg.tag !== "string") return;

  if (msg.tag === "Preload") {
    try {
      await ensureModule(msg.wasmUrl);
    } catch (err) {
      self.postMessage({
        tag: "WasmLoadFailed",
        payload: { message: err instanceof Error ? err.message : String(err) },
      });
    }
    return;
  }

  if (msg.tag === "RunAnTT") {
    const { requestId, wasmUrl, command, source } = msg;
    const args =
      command === "fmt"
        ? ["antt", "fmt", "--stdout", "/work/src/Lib.antt"]
        : command === "report"
          ? ["antt", "report", "--no-cache", "--arena-nodes", "262144", "/work/src/Lib.antt"]
          : command === "print"
            ? ["antt", "print", "--no-cache", "--arena-nodes", "262144", "/work/src/Lib.antt"]
            : ["antt", "check", "--no-cache", "--arena-nodes", "262144", "/work/src/Lib.antt"];
    const invocation = args.join(" ");
    try {
      const mod = await ensureModule(wasmUrl);
      const res = runWasi(mod, args, {
        "antt-project.json": JSON.stringify({ name: "Playground", src: "src" }),
        "src/Lib.antt": source,
      });
      self.postMessage({
        tag: "RunFinished",
        payload: {
          requestId,
          invocation,
          exitCode: res.exitCode,
          stdout: res.stdout,
          stderr: res.stderr,
          elapsedMs: res.elapsedMs,
        },
      });
    } catch (err) {
      self.postMessage({
        tag: "RunFailed",
        payload: {
          requestId,
          invocation,
          message: err instanceof Error ? err.message : String(err),
        },
      });
    }
  }
};
