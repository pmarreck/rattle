// Copyright 2026 Rattle contributors
// SPDX-License-Identifier: Apache-2.0

//! The order of versions, reading and writing each, and texts that aren't versions.

use versions::{Version, compare, read, write};

/// From first to last. Most are in section 11 of the standard, which doesn't order build metadata.
const ORDER: [&str; 22] = [
    "0.9.9",
    "1.0.0-0",
    "1.0.0-2",
    "1.0.0-11",
    "1.0.0--",
    "1.0.0-alpha",
    "1.0.0-alpha.1",
    "1.0.0-alpha.beta",
    "1.0.0-beta",
    "1.0.0-beta.2",
    "1.0.0-beta.11",
    "1.0.0-rc.1",
    "1.0.0",
    "1.0.0+1",
    "1.0.0+01",
    "1.0.0+2",
    "1.0.0+a",
    "1.0.1",
    "1.1.0",
    "2.0.0",
    "10.0.0",
    "18446744073709551615.0.0",
];

const WRONG: [&str; 18] = [
    "",
    "latest",
    "v1.0.0",
    "1",
    "1.2",
    "1.2.",
    "01.2.3",
    " 1.2.3",
    "1.2.3 ",
    "1.2.3.4",
    "18446744073709551616.0.0",
    "1.2.3-",
    "1.2.3+",
    "1.2.3-a..b",
    "1.2.3-01",
    "1.2.3-a_",
    "1.2.3+a+b",
    "1.2.3-\u{e9}",
];

fn read_text(text: &str) -> Version {
    read(text.as_bytes()).unwrap()
}

fn check_written(text: &str) {
    let version = read_text(text);
    let mut out = vec![0; version.pre.len() + version.build.len() + 64];
    let size = write(version, &mut out).unwrap();
    assert_eq!(&out[..size], text.as_bytes());

    let mut short = vec![0; text.len() - 1];
    assert!(write(version, &mut short).is_none());
}

fn main() {
    for i in 0..ORDER.len() {
        for j in 0..ORDER.len() {
            assert_eq!(compare(read_text(ORDER[i]), read_text(ORDER[j])), i.cmp(&j));
        }
        check_written(ORDER[i]);
    }
    for text in WRONG {
        assert!(read(text.as_bytes()).is_none());
    }

    let most = u64::MAX;
    check_written(&format!("{most}.{most}.{most}-a.0+01.b"));
    check_written(&format!("1.0.0+{}a", "a.".repeat(200)));
}
