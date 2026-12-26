# SHA-256

Rishi Jindal contributed this example in [rattlelang/rattle#80](https://github.com/rattlelang/rattle/pull/80).

This crate is proved to compute SHA-256 as [`specs/Lib.antt`](specs/Lib.antt) defines it, for every text below 2^61 bytes. We compared that definition with FIPS 180-4 by reading. `finish` trusts the caller's total length. An inconsistent length falls outside the guarantee that the result is the message digest. It uses only `core`.

```rattle
let digest: [u8; 32] = sha256::digest(text);

// Or in pieces. Each but the last is whole blocks of 64 bytes.
let state = sha256::blocks(sha256::start(), first);
let state = sha256::blocks(state, second);
let digest = sha256::finish(state, rest, len_of_it_all);
```

```sh
bazel build //examples/sha256       # proves it
bazel test //examples/sha256/...    # also runs the standard's examples
```

## What is proved

[`specs/Lib.antt`](specs/Lib.antt) follows the standard, section by section, in about 160 lines. That is what you need to read, with the contracts in [`src/lib.rt`](src/lib.rt).

- `digest(text)` is `specs.sha256 text`, and `blocks` and `finish` give what their contracts say.
- Hashing in pieces is the same as hashing at once: `blocks-joined` and `pieces` in [`proofs/Pieces.antt`](proofs/Pieces.antt).
- Within their preconditions, the functions never panic and always return.

To see a proof fail, change a digit of a constant in `src/lib.rt` and build it again.

## What isn't

- **That the definition is the standard's.** Compare them yourself. The tests check it only for five texts.
- **Your calls.** A program that is built without proofs must keep the preconditions itself: whole blocks for `blocks`, and fewer than 64 bytes for `rest`.
- **How long it takes.** It is written to be read, and isn't tuned. Nothing says that it takes the same time for all inputs, so think before you hash secrets with it.
