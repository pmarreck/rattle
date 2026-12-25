// Copyright 2026 Anthropic PBC
// SPDX-License-Identifier: Apache-2.0

//! The line that a terminal shows while antt checks.
#![cfg(any(target_os = "linux", target_os = "macos"))] // (for its pseudoterminal)

mod common;

use std::io::Read;
use std::process::{Command, Output, Stdio};

/// What antt gets for standard error.
#[derive(Clone, Copy)]
enum Errors {
    Pipe,
    Terminal,
}

/// Runs `program` with a terminal for standard error alone, and gives what the terminal got as its standard error.
fn on_a_terminal(mut program: Command) -> Output {
    let (mut ours, its) = antt_process_sys::terminal().expect("a terminal");
    let mut run = (program.stdout(Stdio::piped()).stderr(its).spawn()).expect("it runs");
    // (`program` keeps its copy of the terminal open, and reading ends when the last copy is closed)
    drop(program);
    let mut stdout = run.stdout.take().expect("a pipe");
    let reads = std::thread::spawn(move || {
        let mut all = Vec::new();
        stdout.read_to_end(&mut all).expect("standard output");
        all
    });
    let (mut stderr, mut some) = (Vec::new(), [0; 4096]);
    loop {
        match ours.read(&mut some) {
            Ok(0) => break,
            Ok(n) => stderr.extend_from_slice(&some[..n]),
            Err(e) if e.kind() == std::io::ErrorKind::Interrupted => {}
            // (so Linux tells the end)
            Err(e) if antt_process_sys::ends_a_terminal(&e) => break,
            Err(e) => panic!("the terminal: {e}"),
        }
    }
    let status = run.wait().expect("it ends");
    let stdout = reads.join().expect("a reader");
    Output {
        status,
        stdout,
        stderr,
    }
}

/// The end of the last drawing, and the erasing.
const ERASED: &str = "\x1b8\x1b[K";
const BASE: &str = "pub data ℕ : Type 0 where\n  zero : ℕ\n  suc : ℕ → ℕ\n";
/// Four million calls, to outlast the wait before the first drawing. Then a refusal.
const SLOW: &str = "from l.Base use ℕ, zero, suc

data Way : Type 0 where
  here : Way
  left : Way → Way
  right : Way → Way

abbrev both : ℕ → ℕ → ℕ
both zero b = b
both (suc a) b = b

abbrev calls : ℕ → Way → ℕ
calls zero w = zero
calls (suc n) w = both (calls n (left w)) (calls n (right w))

abbrev At : ℕ → Type 0
At zero = ℕ
At (suc n) = ℕ

slow : At (calls 22 here)
slow = zero

wrong : ℕ
wrong = ℕ
";

struct Project(std::path::PathBuf);

impl Project {
    fn new() -> Project {
        let dir = option_env!("CARGO_TARGET_TMPDIR")
            .map_or_else(std::env::temp_dir, std::path::PathBuf::from)
            .join(format!("antt-progress-{}", common::unique()));
        std::fs::create_dir_all(dir.join("src")).expect("a folder");
        common::lay_project(&dir, r#"{"name": "l"}"#);
        common::write(dir.join("src/Base.antt"), BASE).expect("a file");
        common::write(dir.join("src/Slow.antt"), SLOW).expect("a file");
        Project(dir)
    }

    /// `antt check what` over an empty cache, with `errors` for standard error: the exit status with standard output, and standard error up to the summary's seconds.
    fn check(&self, errors: Errors, env: &[(&str, &str)], what: &str) -> (String, String) {
        let mut antt = Command::new(common::antt_program());
        antt.args(["check", what])
            .current_dir(&self.0)
            .env("ANTT_CACHE_DIR", self.0.join(common::unique()))
            .env("TERM", "xterm")
            .env_remove("CI")
            .env_remove("ANTT_CACHE_DEBUG")
            .envs(env.iter().copied());
        let out = match errors {
            Errors::Pipe => antt.output().expect("it runs"),
            Errors::Terminal => on_a_terminal(antt),
        };
        let stdout = String::from_utf8_lossy(&out.stdout);
        let stderr = String::from_utf8_lossy(&out.stderr).replace("\r\n", "\n");
        let timeless = stderr.split(" not, in ").next().expect("a first piece");
        (format!("{:?} {stdout}", out.status.code()), timeless.into())
    }
}

impl Drop for Project {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

#[test]
fn a_terminal_is_shown_the_line_and_then_what_a_pipe_gets() {
    let project = Project::new();
    for (what, count, doing) in [
        (".", "/3] ", " s, checking l.Slow ("),
        ("src/Slow.antt", "[1/2] ", " s, checking src/Slow.antt"),
    ] {
        let piped = project.check(Errors::Pipe, &[], what);
        assert!(piped.0.starts_with("Some(1) "), "PREMISE: {piped:?}");
        let (stdout, stderr) = project.check(Errors::Terminal, &[], what);
        let (drawn, after) = stderr.rsplit_once(ERASED).expect("drawn and erased");
        assert!(drawn.contains(count) && drawn.contains(doing), "{drawn:?}");
        assert!(!drawn.contains('\n'), "{drawn:?}");
        assert_eq!((stdout, after.to_string()), piped);
    }
}

#[test]
fn a_terminal_that_cannot_use_the_line_does_not_get_it() {
    let project = Project::new();
    for set in [("CI", "true"), ("TERM", "dumb"), ("ANTT_CACHE_DEBUG", "1")] {
        let began = std::time::Instant::now();
        let (stdout, stderr) = project.check(Errors::Terminal, &[set], ".");
        let was_long = began.elapsed().as_millis() > 700;
        assert!(stdout.starts_with("Some(1) ./src") && was_long, "PREMISE");
        assert!(!stderr.contains('\x1b'), "{set:?}: {stderr:?}");
    }
}
