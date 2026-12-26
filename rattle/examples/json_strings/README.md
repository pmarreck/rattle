# JSON strings

Rishi Jindal contributed this example in [rattlelang/rattle#80](https://github.com/rattlelang/rattle/pull/80).

This crate reads and writes the content of JSON strings, after section 7 of [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259#section-7). It assumes that raw text is valid UTF-8, and it refuses escapes of lone surrogates, which the RFC's grammar admits. It uses only `core` and allocates nothing. The rest of JSON isn't here.

```rattle
let mut quoted = [0; 32];
let size = json_strings::write(b"a \"b\"", &mut quoted)?;
// quoted[..size] is "a \"b\"" with its quotes.

let mut text = [0; 32];
let (n, end) = json_strings::read(&quoted[1..size], &mut text)?;
// text[..n] is a "b" again, and quoted[1 + end] is the last quote.
```

```sh
bazel build //examples/json_strings       # proves it
bazel test //examples/json_strings/...    # also runs its tests
```

## What is proved

[`specs/Lib.antt`](specs/Lib.antt) says what the text between two quotes means, with all escapes and surrogate pairs. It has about 130 lines.

- **Reading.** If `read` gives a text, that is what the string means, up to the first quote that isn't escaped. If it gives `None` and `out` is as long as the input, the string means nothing: it has no such quote, or something before it isn't allowed.
- **Writing.** `write` gives the text with its escapes, between quotes. It always has room if `out` has six times the text's bytes and 2 more.
- **Reading what was written gives the same text, and stops at its last quote, whatever follows:** `read-back` in [`proofs/Strings.antt`](proofs/Strings.antt). So no text can end its string early and turn into other JSON.
- The functions never panic and always return.

To see a proof fail, let `src/read.rt` accept the control character `0x1f`.

## What isn't

- **That the definition is the standard's.** Compare them yourself. The proofs check it against ten examples, and the tests against more.
- **Half of a surrogate pair.** The standard's grammar admits one alone, as in `"\uD800"`, and warns that readers differ on it. `read` refuses it.
- **UTF-8.** Bytes from 128 on are copied and not checked. If the bytes before the first quote that isn't escaped aren't valid UTF-8, neither is the text. `read` doesn't look at what follows that quote.
