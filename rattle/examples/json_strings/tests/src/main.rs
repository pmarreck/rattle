// Copyright 2026 Rattle contributors
// SPDX-License-Identifier: Apache-2.0

//! Reads and writes each character of ASCII and a few others, and reads strings that aren't allowed.

use json_strings::{read, write};

/// What follows a string's first quote, what it means, and where its last quote is.
const RIGHT: [(&[u8], &str, usize); 9] = [
    (b"\"", "", 0),
    (b"a\" b\"", "a", 1),
    (b"\\\"\\\\\\/\\b\\f\\n\\r\\t\"", "\"\\/\u{8}\u{c}\n\r\t", 16),
    (b"\\u0041\\u00e9\\u20AC\"", "A\u{e9}\u{20ac}", 18),
    (b"\\ud83d\\ude00\"", "\u{1f600}", 12),
    (b"\\uDBFF\\uDFFF\"", "\u{10ffff}", 12),
    (b"\\u0000\"", "\0", 6),
    (b"\xc3\xa9\x7f\"", "\u{e9}\u{7f}", 3),
    (b"\\u005c\"", "\\", 6),
];

const WRONG: [&[u8]; 15] = [
    b"",
    b"a",
    b"a\\\"",
    b"\\",
    b"a\nb\"",
    b"\x1f\"",
    b"\\x\"",
    b"\\u12\"",
    b"\\u12g4\"",
    b"\\u+123\"",
    b"\\ud800\"",
    b"\\ud800x\"",
    b"\\ud800\\n\"",
    b"\\ud800\\ud800\"",
    b"\\udc00\"",
];

fn check(text: &str, expected: &str) {
    let mut out = vec![0; 6 * text.len() + 2];
    let size = write(text.as_bytes(), &mut out).unwrap();
    assert_eq!(&out[..size], expected.as_bytes());

    let mut again = vec![0; size];
    let (n, end) = read(&out[1..size], &mut again).unwrap();
    assert_eq!(&again[..n], text.as_bytes());
    assert_eq!(end, size - 2);

    let mut short = vec![0; size - 1];
    assert!(write(text.as_bytes(), &mut short).is_none());
}

fn main() {
    for (text, expected, end) in RIGHT {
        let mut out = vec![0; text.len()];
        let (size, at) = read(text, &mut out).unwrap();
        assert_eq!((&out[..size], at), (expected.as_bytes(), end));
    }
    for text in WRONG {
        assert!(read(text, &mut vec![0; text.len()]).is_none());
    }

    for n in 0..128u8 {
        let one = String::from(n as char);
        let expected = match n {
            8 => String::from("\"\\b\""),
            9 => String::from("\"\\t\""),
            10 => String::from("\"\\n\""),
            12 => String::from("\"\\f\""),
            13 => String::from("\"\\r\""),
            0..32 => format!("\"\\u{n:04x}\""),
            34 | 92 => format!("\"\\{one}\""),
            _ => format!("\"{one}\""),
        };
        check(&one, &expected);
    }
    check("", "\"\"");
    check(
        "a\n\u{e9}\u{20ac}\u{1f600}",
        "\"a\\n\u{e9}\u{20ac}\u{1f600}\"",
    );
}
