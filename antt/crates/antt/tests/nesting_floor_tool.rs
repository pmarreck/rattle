// Copyright 2026 Anthropic PBC
// SPDX-License-Identifier: Apache-2.0

//! The floor under how deep a text may nest, asked of the build under test before a landing. The comment at the top of
//! `tools/nesting-floor/floor.py` says what the number is, and that each profile tells of itself. This file asks as that
//! tool does, with its text and its two controls, so that the tests need no Python. The tool has more: it looks for the edge.
//!
//! The text is antt's, and antt's exit statuses and one line of its output are read. So a change to antt's syntax or messages
//! that breaks those is seen here too.
#![cfg(target_os = "linux")] // the depths were measured on x86-64 Linux

mod common;

use std::os::unix::process::ExitStatusExt;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

const FLOOR: usize = 56_000;
const SHALLOW: usize = 100;
/// A check that takes longer hangs.
const PATIENCE: Duration = Duration::from_secs(120);
const OVERFLOWED: &str = "has overflowed its stack";

/// One function, whose second clause nests `depth` recursive calls.
fn text(depth: usize, first_clause: &str) -> String {
    let (opened, closed) = ("f n (".repeat(depth - 1), ")".repeat(depth - 1));
    format!(
        "pub data ℕ : Type 0 where\n  zero : ℕ\n  suc : ℕ → ℕ\n\nabbrev pub f : ℕ → ℕ → ℕ\n{first_clause}\nf (suc n) = λ x. {opened}f n x{closed}\n"
    )
}

/// How a check ended.
#[derive(Debug)]
struct Ended {
    code: Option<i32>,
    signal: Option<i32>,
    stderr: String,
}

/// `program check --no-cache Lib.antt` on `source`, in a project of its own. None if it did not end in `patience`.
fn ran(program: &[&str], source: &str, patience: Duration) -> Option<Ended> {
    let dir: PathBuf = std::env::temp_dir().join(format!("antt-nesting-{}", common::unique()));
    std::fs::create_dir_all(&dir).expect("a folder");
    std::fs::write(dir.join("Lib.antt"), source).expect("the text");
    std::fs::write(
        dir.join("antt-project.json"),
        "{\"name\": \"scratch\", \"src\": \".\"}\n",
    )
    .expect("a project file");
    // (a file and no pipe, which could fill while nobody reads)
    let said = dir.join("stderr");
    let mut run = Command::new(program[0])
        .args(&program[1..])
        .args(["check", "--no-cache", "Lib.antt"])
        .current_dir(&dir)
        .stdout(Stdio::null())
        .stderr(std::fs::File::create(&said).expect("a file"))
        .spawn()
        .expect("it runs");
    let began = Instant::now();
    let status = loop {
        if let Some(status) = run.try_wait().expect("a status") {
            break Some(status);
        }
        if began.elapsed() > patience {
            run.kill().expect("it is ours");
            run.wait().expect("it ends");
            break None;
        }
        std::thread::sleep(Duration::from_millis(20));
    };
    let stderr = String::from_utf8_lossy(&std::fs::read(&said).expect("its output")).into_owned();
    let _ = std::fs::remove_dir_all(&dir);
    status.map(|it| Ended {
        code: it.code(),
        signal: it.signal(),
        stderr,
    })
}

#[derive(Debug, PartialEq)]
enum Verdict {
    Admits,
    /// The shallow nest is admitted and the deep one is not, and antt gives the verdict that its stack ran out.
    SaysOutOfStack,
    /// The same, but the program was killed, and Rust says that its stack overflowed. antt should have seen it coming.
    Overflows,
    /// The same, and nothing says that it was the stack.
    Refuses,
    /// A control failed: which.
    CannotTell(&'static str),
}

/// What `program` makes of a nest of `depth` calls. Two controls go first, so that a program or a text that is broken some
/// other way is not taken for one that ran out of stack.
fn verdict(program: &[&str], depth: usize, patience: Duration) -> (Verdict, String) {
    let asked = |depth, clause| {
        let ended = ran(program, &text(depth, clause), patience);
        let code = ended.as_ref().and_then(|it| it.code);
        (code, format!("{ended:?}"), ended)
    };
    let (code, how, _) = asked(SHALLOW, "f zero = λ x. x");
    if code != Some(0) {
        return (Verdict::CannotTell("the shallow nest is not admitted"), how);
    }
    let (code, how, _) = asked(SHALLOW, "f zero = zero");
    if code != Some(1) {
        return (Verdict::CannotTell("a wrong type is not refused"), how);
    }
    let (code, how, ended) = asked(depth, "f zero = λ x. x");
    if code == Some(0) {
        return (Verdict::Admits, how);
    }
    let Some(ended) = ended else {
        return (Verdict::Refuses, how);
    };
    // (the first verdict that it prints is the one on the text)
    let first = (ended.stderr.lines()).find_map(|l| l.strip_prefix("Lib.antt: verdict "));
    let verdict = match (ended.signal, first) {
        (None, Some(it)) if it.starts_with("out-of-stack:") => Verdict::SaysOutOfStack,
        (Some(_), _) if ended.stderr.contains(OVERFLOWED) => Verdict::Overflows,
        _ => Verdict::Refuses,
    };
    (verdict, how)
}

/// The floor. If it gives way, a level of the nest has grown by a quarter or so: `floor.py` says where to look.
#[test]
fn the_build_under_test_admits_the_floor() {
    let (verdict, how) = verdict(&[common::antt_program()], FLOOR, PATIENCE);
    assert_eq!(verdict, Verdict::Admits, "{how}");
}

/// Where antt does run out of stack, it says so, by its verdict and an exit of its own: a crash won't do. The depth is far beyond what a stack of 1,024 MiB holds: this profile admits
/// 240,000 calls and not 400,000. If antt admits it one day, raise it.
#[test]
fn antt_says_so_where_the_stack_runs_out() {
    let (verdict, how) = verdict(&[common::antt_program()], 600_000, PATIENCE);
    assert_eq!(verdict, Verdict::SaysOutOfStack, "{how}");
}

/// Stand-ins for antt: scripts that answer by the text that they are given, as in `floor.py --cases`. Each case is one way to
/// mistake something else for a full stack, or a program that says yes to everything for one that passes.
#[test]
fn the_verdict_is_not_fooled() {
    let refuses = r#"if grep -q "^f zero = zero$" Lib.antt; then exit 1; fi"#;
    let deep = r#"test "$(wc -c < Lib.antt)" -gt 5000"#;
    let says = |it| format!("echo 'Lib.antt: verdict {it}: nothing here was found wrong.' >&2");
    let is_deep = |then: &str| format!("{refuses}; if {deep}; then {then}; fi; exit 0");
    let shallow = Verdict::CannotTell("the shallow nest is not admitted");
    let wrong_type = Verdict::CannotTell("a wrong type is not refused");
    let two = format!("{}; {}; exit 3", says("step-limit"), says("out-of-stack"));
    for (script, wanted) in [
        (format!("{refuses}; exit 0"), Verdict::Admits),
        (
            is_deep(&format!("{}; exit 3", says("out-of-stack"))),
            Verdict::SaysOutOfStack,
        ),
        (
            is_deep(&format!(
                "echo 'thread main {OVERFLOWED}' >&2; kill -ABRT $$"
            )),
            Verdict::Overflows,
        ),
        // (a verdict and then a crash is a crash)
        (
            is_deep(&format!("{}; kill -ABRT $$", says("out-of-stack"))),
            Verdict::Refuses,
        ),
        (
            is_deep(&format!("{}; exit 3", says("step-limit"))),
            Verdict::Refuses,
        ),
        (is_deep(&two), Verdict::Refuses),
        (is_deep("kill -SEGV $$"), Verdict::Refuses),
        (is_deep("exec sleep 30"), Verdict::Refuses),
        ("echo 'Lib.antt:1:1: Parse: no' >&2; exit 1".into(), shallow),
        ("exit 0".into(), wrong_type),
        (
            r#"if grep -q "^f zero = zero$" Lib.antt; then exit 3; fi"#.into(),
            Verdict::CannotTell("a wrong type is not refused"),
        ),
    ] {
        // (`sh -c SCRIPT NAME ARGUMENT…`: the arguments that antt would get go unread)
        let (got, how) = verdict(&["sh", "-c", &script, "sh"], 2_000, Duration::from_secs(5));
        assert_eq!(got, wanted, "{script}: {how}");
    }
}
