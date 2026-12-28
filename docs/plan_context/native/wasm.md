# Run the proved program in a browser

A visitor should be able to drop a file on the page, run the Rattle encoder locally, decode the result and compare every byte. Then let them change a store offset. A worked example should show them why the previous proof no longer applies, even if their file still comes back intact.

The [playground](../../../site/js/wasi-worker.js) runs AnTT. The [checksum benchmark](../../../site/wasm/adler32_bench.wat) uses two hand-written loops. Neither demonstration establishes a translation from Rattle to WebAssembly.

Keep the interactive codec demo and the PrintableBinary download private until the maintainer clears them for publication.

## What would count as a result

1. Start with PrintableBinary's buffer functions. Publish the Rattle source, the proved intermediate program (MIR), the exact Wasm bytes, their hashes, a proof and the command to check it independently. Check the bytes the page will instantiate, including the module's imports, exports, initial memory and any start function. Show which checks ran locally, which ran at build time and what the visitor has to trust.
2. Prove that every execution from a permitted call matches the MIR, including writes, return values and failures. Account for extra target steps, traps, live memory, stack use and any host calls. Include the cost of a failing path. Give the JS adapter a precise calling convention and check inputs against it. Exercise the same module outside the browser. Give the WASI command line its own proof obligations for I/O.
3. Repeat for the original zlib library and gzip. Keep the native targets and their test suites. Compare the decoded bytes across targets. Publish the failing examples too. Check that changing a reachable store breaks the proof, that an unrelated module fails the identity check, and that a buffer one byte short follows the specified failure path.

Treat Memory64 support and the command-line interface as separate targets. Start the command line with wasm32 and the [WASI Preview 1 ABI used by wasi-libc](https://github.com/WebAssembly/wasi-libc/blob/main/libc-bottom-half/headers/public/wasi/wasip1.h). That header requires wasm32. Prove the 32-bit layout, including I/O buffer descriptors, before using this interface.

## Prove addresses fit before narrowing

One live byte at offset 2^32 takes almost no space but loses its address under a direct cast to 32 bits. For wasm32, prove a layout of all reachable objects, including static data, stack and heap. Prove the correspondence of pointers, lengths, arithmetic and observable results. Each access must fit the current memory. A range may end exactly at 2^32 even though no byte starts there. Test the last legal byte, a crossing access, a wrapped offset and failure to grow memory. Refuse the narrower translation if any obligation remains open.

The [Wasm memory instructions](https://webassembly.github.io/spec/core/syntax/instructions.html#memory-instructions) add the static offset to the address before checking the whole access. Treat an explicit wrapping integer addition separately. Keep the guest's linear memory, the engine's call stack and the host's allocations separate. A bound on Wasm operations alone gives no bound on native instructions or elapsed time.

Prove that each access belongs to the intended live object. Address zero and gaps between objects can be inside linear memory. A misplaced store there can succeed silently.

If the compiler gives addressable locals a stack in linear memory, prove its maximum extent or prove a check before each frame is used. A frame that overruns its reserved area could overwrite the heap or static data without leaving linear memory. Test the exact last frame that fits and the first that would overlap another object.

## What remains trusted

A browser run relies on the engine and its host. In particular, [the JavaScript interface](https://www.w3.org/TR/wasm-js-api-2/) leaves the form of a stack overflow exception to the implementation. State the stack and resource assumptions before claiming successful completion.

Start with a standalone interpreter. Prove that it rejects invalid and unsupported modules and that its exact machine code implements the supported Wasm instructions under a stated processor model. Compose that result with the module proof. State the remaining assumptions about the processor, startup, memory, OS and imports. The result would apply to that interpreter. A browser using a different engine would still have to trust its own engine. A just-in-time compiler would also need a proof of its translation or a verified check of each generated program.
