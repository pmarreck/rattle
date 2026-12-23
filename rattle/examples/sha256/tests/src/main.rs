// Copyright 2026 Rattle contributors
// SPDX-License-Identifier: Apache-2.0

//! The published examples of FIPS 180-4, at once and in pieces of 1, 3 and 1,024 blocks.

fn hex(bytes: [u8; 32]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

fn in_pieces(text: &[u8], blocks: usize) -> [u8; 32] {
    let whole = text.len() / 64 * 64;
    let mut state = sha256::start();
    for piece in text[..whole].chunks(64 * blocks) {
        assert!(piece.len() % 64 == 0);
        state = sha256::blocks(state, piece);
    }
    sha256::finish(state, &text[whole..], text.len())
}

fn check(text: &[u8], expected: &str) {
    assert_eq!(hex(sha256::digest(text)), expected);
    for blocks in [1, 3, 1024] {
        assert_eq!(hex(in_pieces(text, blocks)), expected);
    }
}

fn main() {
    check(
        b"",
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
    );
    check(
        b"abc",
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    );
    check(
        b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
        "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
    );
    check(
        b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
        "cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1",
    );
    check(
        &vec![b'a'; 1_000_000],
        "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0",
    );
}
