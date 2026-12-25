// Copyright 2026 Anthropic PBC
// SPDX-License-Identifier: Apache-2.0

//! `fixtures/calls`: texts at the spot where a recursive call is matched to its induction hypothesis (
//! matches §11.8). `fixtures/calls/README.md` says where they come from. `TABLE.tsv` gives for each what a right antt says and what
//! antt said in a recorded run. The two differ where antt was at fault, so these are no fixtures of the accept and reject
//! gates. What is held here: antt says the one or the other, so that nothing gets worse unseen and a cure needs no edit.
//!
//! The second test runs the nets of `fixtures/calls/nets`. The last makes a twin of every accept fixture that has a recursive call ([`twins`]), and the one before it checks how twins are made.
//! A twin has an `unfold … in` at the head of such a clause, and is one more spelling of its source (`fixtures/calls/README.md`).

mod common;

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::process::Command;

fn antt_root() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..")
}

/// antt run on `text`, alone in a project of its own under `dir`, with its axioms accepted: its exit status, all that it printed, and whether the text has a hole.
fn run(dir: &Path, text: &str) -> (Option<i32>, String, bool) {
    let _ = std::fs::remove_dir_all(dir);
    std::fs::create_dir_all(dir).expect("a folder");
    common::scratch_project(dir);
    let file = dir.join("Text.antt");
    common::write(&file, text).expect("written");
    let code = (text.lines()).filter(|l| !l.trim_start().starts_with("--"));
    let holes = code.clone().any(|l| l.contains('?') || l.contains("{!"));
    let mut args = vec!["check", "--no-cache"];
    if holes {
        args.push("--allow-holes");
    }
    let antt = |more: &[&str]| {
        let out = Command::new(common::antt_program())
            .args(&args)
            .args(more)
            .arg(&file)
            .output()
            .expect("antt runs");
        let said = [out.stdout, out.stderr].map(|s| String::from_utf8_lossy(&s).into_owned());
        (out.status.code(), said.concat())
    };
    let first = antt(&[]);
    let axioms: Vec<&str> = (first.1.lines())
        .filter_map(|l| Some(l.split_once(".antt: axiom: ")?.1))
        .collect();
    let (code, said) = match axioms.is_empty() {
        true => first.clone(),
        false => antt(&["--allow-axioms", &axioms.join(",")]),
    };
    let _ = std::fs::remove_dir_all(dir);
    (code, said, holes)
}

/// What antt says of `text` ([`run`]): `accept`, `accept-with-holes`, `reject KIND` (the first refusal's), or `fault` (exit status 3, or any
/// other); and ` panic` after it where antt admitted the text and a panic was printed on the way.
fn verdict(dir: &Path, text: &str) -> String {
    let (code, said, holes) = run(dir, text);
    match code {
        Some(0) => {
            let panic = if said.contains("panicked at") {
                " panic"
            } else {
                ""
            };
            format!("accept{}{panic}", if holes { "-with-holes" } else { "" })
        }
        // (`FILE:LINE:COLUMN: KIND: …`, or `… unsolved ?0 …`)
        Some(1) => (said.lines())
            .filter_map(|l| l.split_once(".antt:")?.1.splitn(3, ':').nth(2))
            .filter_map(|rest| rest.split_whitespace().next())
            .map(|kind| format!("reject {}", kind.trim_end_matches(':')))
            .next()
            .unwrap_or_else(|| format!("reject, and no kind was read in: {said}")),
        _ => "fault".to_string(),
    }
}

fn scratch(tag: &str) -> PathBuf {
    std::env::temp_dir().join(format!("antt-calls-{tag}-{}", std::process::id()))
}

/// The rows of a table whose lines are fields parted by tabs; a line that begins with `#` is a comment.
fn rows(file: &Path) -> Vec<Vec<String>> {
    let text = std::fs::read_to_string(file).unwrap_or_else(|e| panic!("{}: {e}", file.display()));
    (text.lines())
        .filter(|l| !l.starts_with('#') && !l.trim().is_empty())
        .map(|l| l.split('\t').map(str::to_string).collect())
        .collect()
}

#[test]
fn each_text_is_judged_as_a_right_antt_would_or_as_trunk_did() {
    let folder = antt_root().join("fixtures/calls");
    let table = rows(&folder.join("TABLE.tsv"));
    let listed: BTreeSet<String> = table.iter().map(|r| format!("{}.antt", r[0])).collect();
    let there: BTreeSet<String> = (std::fs::read_dir(&folder).expect("the folder"))
        .map(|e| {
            e.expect("an entry")
                .file_name()
                .to_string_lossy()
                .into_owned()
        })
        .filter(|n| n.ends_with(".antt"))
        .collect();
    assert_eq!(
        listed, there,
        "TABLE.tsv has a row for each text of fixtures/calls, and for nothing else"
    );
    let mut wrong = Vec::new();
    for row in &table {
        let [name, right, trunk] = &row[..] else {
            panic!("a row of TABLE.tsv has three fields: {row:?}")
        };
        let text = std::fs::read_to_string(folder.join(format!("{name}.antt"))).expect("a text");
        let says = verdict(&scratch("table"), &text);
        if says != *right && says != *trunk {
            wrong.push(format!(
                "{name}: antt says `{says}`; right is `{right}`; trunk said `{trunk}`"
            ));
        }
    }
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

/// `fixtures/calls/nets`: many small texts to a file, each written against one kind of call. A line `@@@@ NAME<tab>VERDICT` begins a text; a line that begins
/// with `#` before the first of them is a comment. antt says of each what its line says.
#[test]
fn the_nets_are_judged_as_their_lines_say() {
    let folder = antt_root().join("fixtures/calls/nets");
    let mut files: Vec<PathBuf> = (std::fs::read_dir(&folder).expect("the folder"))
        .map(|e| e.expect("an entry").path())
        .collect();
    files.sort();
    let (mut texts, mut wrong) = (0, Vec::new());
    for file in &files {
        let all = std::fs::read_to_string(file).expect("a net");
        for entry in all.split("\n@@@@ ").skip(1) {
            let (line, text) = entry.split_once('\n').expect("a text after its line");
            let (name, verdict_wanted) = line.split_once('\t').expect("a name, a tab, a verdict");
            let says = verdict(&scratch("nets"), text);
            texts += 1;
            if says != verdict_wanted {
                wrong.push(format!(
                    "{}: {name}: antt says `{says}`; its line says `{verdict_wanted}`",
                    file.display()
                ));
            }
        }
    }
    assert!(
        texts >= 108,
        "only {texts} texts were read: has the nets' form moved?"
    );
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

/// What a twin declares after its header, as in `tools/call-twins/twins.py`.
const DECLARED: &str = concat!(
    "data ZZ0 : Type 0 where\n  zz0c : ZZ0\n  zz1c : ZZ0\n\ndata ZZI (a : ZZ0) : ZZ0 → Type 0 where\n  zzrf : ZZI a a\n\nzzdd : ZZ0 → ZZ0\nzzdd x = x\n\n",
    "abbrev zzidw {ℓ} : {A : Type ℓ} → ZZ0 → A → A\nzzidw zz0c x = x\nzzidw zz1c x = x\n\nabbrev zzsq {ℓ} : {A : Type ℓ} → {b : ZZ0} → A → ZZI b zz0c → A\nzzsq x p = x\n\n",
    "data ZZJ {ℓ} {A : Type ℓ} (a : A) : A → Type ℓ where\n  zzjr : ZZJ a a\n\nabbrev zzsame {ℓ κ} : {A : Type ℓ} {B : Type κ} → (b x : B) → A → ZZJ b x → A\nzzsame b x r p = r\n\n",
);
/// What stands at the head of a twin's clauses, as there.
const HEAD: &str = "let zz00 : ZZ0 = unfold zzdd in zz0c in ";

/// How many more of `(` and `{` than of `)` and `}` a line has.
fn opened(line: &str) -> i64 {
    line.chars().fold(0, |d, c| match c {
        '(' | '{' => d + 1,
        ')' | '}' => d - 1,
        _ => d,
    })
}

/// Where the clause's own ` = ` stands: outside every bracket.
fn own_equals(line: &str) -> Option<usize> {
    let mut depth = 0;
    for (i, c) in line.char_indices() {
        match c {
            '(' | '{' | '⦃' | '[' => depth += 1,
            ')' | '}' | '⦄' | ']' => depth -= 1,
            _ if depth == 0 && line[i..].starts_with(" = ") => return Some(i),
            _ => {}
        }
    }
    None
}

/// Whether a line of the header begins here: not the blocks `mod _` and `module _`, and not the signature of a name `from`.
fn begins_a_header_line(line: &str) -> bool {
    let mut rest = line;
    while let Some(it) = (rest.strip_prefix("unfoldable ")).or_else(|| rest.strip_prefix("pub ")) {
        rest = it;
    }
    let Some((word, after)) = rest.split_once(' ') else {
        return false;
    };
    let is_a_block = after
        .strip_prefix('_')
        .is_some_and(|it| it.is_empty() || it.starts_with([' ', '(', '{']));
    match word {
        "from" => !after.starts_with([':', '{']) && !is_a_block,
        "use" | "mod" | "module" => !is_a_block,
        _ => false,
    }
}

/// The line before which a declaration may be put: after the leading comments and the header's last line, with the lines over which that goes on.
fn after_the_header(lines: &[&str]) -> usize {
    let is_said = |l: &str| !l.starts_with("--") && !l.trim().is_empty();
    let mut after = lines.iter().take_while(|l| !is_said(l)).count();
    let mut i = after;
    while i < lines.len() {
        if begins_a_header_line(lines[i]) && own_equals(lines[i]).is_none() {
            let mut depth = opened(lines[i]);
            while i + 1 < lines.len() && (depth > 0 || lines[i + 1].starts_with(' ')) {
                i += 1;
                depth += opened(lines[i]);
            }
            after = i + 1;
        } else if is_said(lines[i]) {
            break;
        }
        i += 1;
    }
    after
}

/// Whether `line` is a clause with arguments, whose right-hand side calls the function that it is a clause of.
fn calls_itself(line: &str) -> bool {
    let Some((name, rest)) = line.split_once(char::is_whitespace) else {
        return false;
    };
    let Some(at) = own_equals(line) else {
        return false;
    };
    // (`f = …` has no arguments, and its `=` follows the name at once)
    let rest: Vec<char> = rest.chars().collect();
    let has_equals =
        (rest.windows(3)).any(|w| w[0].is_whitespace() && w[1] == '=' && w[2].is_whitespace());
    if name.is_empty() || name.contains(['=', ':', '(', ')', '{', '}']) || !has_equals {
        return false;
    }
    let right = &line[at + " = ".len()..];
    right.match_indices(name).any(|(i, _)| {
        let before = right[..i].chars().next_back();
        let after = right[i + name.len()..].chars().next();
        before.is_none_or(|c| c.is_whitespace() || c == '(')
            && after.is_some_and(char::is_whitespace)
    })
}

/// The twin of `text`, as `tools/call-twins/twins.py` makes it in its mode U: [`HEAD`] at the head of each one-line clause with a recursive call.
/// None if it has no such clause, or is no text to make one of.
fn twin(text: &str) -> Option<String> {
    let begins: String = text.chars().take(40).collect();
    let says_more = |l: &str| !l.trim_start().starts_with("--") && l.contains('?');
    if text.chars().count() > 12_000
        || !begins.contains("expect: accept")
        || text.split('\n').any(says_more)
        || text.contains("{!")
        || text.contains("ZZ0")
    {
        return None;
    }
    let lines: Vec<&str> = text.split('\n').collect();
    let mut made: Vec<String> = lines.iter().map(ToString::to_string).collect();
    let mut any = false;
    for (i, line) in lines.iter().enumerate() {
        let goes_on = lines.get(i + 1).is_some_and(|l| l.starts_with(' '));
        if line.starts_with("--") || line.starts_with(' ') || goes_on || !calls_itself(line) {
            continue;
        }
        made[i].insert_str(own_equals(line)? + " = ".len(), HEAD);
        any = true;
    }
    made.insert(after_the_header(&lines), DECLARED.to_string());
    any.then(|| made.join("\n"))
}

/// The twins of the texts below `folder`, by the names that `tools/call-twins/twins.py` gives them.
fn twins(folder: &Path) -> BTreeMap<String, String> {
    let (mut folders, mut twins) = (vec![folder.to_path_buf()], BTreeMap::new());
    while let Some(next) = folders.pop() {
        for entry in std::fs::read_dir(&next).expect("a folder") {
            let path = entry.expect("an entry").path();
            if path.is_dir() {
                folders.push(path);
            } else if path.extension().is_some_and(|it| it == "antt") {
                let Some(twin) = twin(&std::fs::read_to_string(&path).expect("a text")) else {
                    continue;
                };
                let below = path
                    .strip_prefix(folder)
                    .expect("below it")
                    .to_string_lossy();
                let name = below.replace('/', "__").replace(".antt", "");
                let skipped = name.chars().count().saturating_sub(90);
                let name: String = name
                    .chars()
                    .skip(skipped)
                    .chain("--U.antt".chars())
                    .collect();
                assert!(
                    twins.insert(name.clone(), twin).is_none(),
                    "two twins of one name: {name}"
                );
            }
        }
    }
    twins
}

/// The cases of `tools/call-twins/twins.py --cases`, and what a clause's twin looks like.
#[test]
fn a_twin_is_made_where_and_how_it_should_be() {
    for header in [
        "use a.B.{\n  c,\n}\nunfoldable pub use a.D.*\nmodule {ℓ}\n    (x : A)\nuse (a.E x) as F",
        "from a.B use\n    c\nunfoldable pub from a.D use *\nmod M {ℓ}\n    (x : A) where\nuse a.E x as F",
        "mod C\n\nfrom a.B {x = y} use c",
    ] {
        let text = format!("{header}\n\n-- c\nf : A\n");
        let lines: Vec<&str> = text.split('\n').collect();
        assert_eq!(
            after_the_header(&lines),
            header.split('\n').count(),
            "{header}"
        );
    }
    for first in [
        "module _ (x : A) where",
        "mod _ (x : A) where",
        "mod _",
        "from : A",
        "from {ℓ} : A",
        "from x = x",
    ] {
        assert_eq!(
            after_the_header(&["use a.B", first, "  f : A"]),
            1,
            "{first}"
        );
    }
    for (line, calls) in [
        ("f (suc n) = f n", true),
        ("f (suc n) = (f)", false),
        ("f (suc n) = g (f n)", true),
        ("f (suc n) = g ff n", false),
        ("f = f x", false),
        ("f {x = y} n = f n x", true),
    ] {
        assert_eq!(calls_itself(line), calls, "{line}");
    }
    let made =
        twin("-- expect: accept\nuse a.B\n\nf zero = zero\nf (suc n) = f n\n").expect("a twin");
    let wanted =
        format!("-- expect: accept\nuse a.B\n{DECLARED}\n\nf zero = zero\nf (suc n) = {HEAD}f n\n");
    assert_eq!(made, wanted);
    assert_eq!(twin("-- expect: accept\nf zero = zero\n"), None);
    assert_eq!(twin("-- expect: reject\nf (suc n) = f n\n"), None);
}

/// Every accept fixture with a recursive call in a one-line clause, with an `unfold … in` at the head of each such clause, so that nothing
/// is carried from the reading of the clause as written. Such a twin is a right text. antt admits it, but for those that
/// `fixtures/calls/TWINS-REFUSED.tsv` lists with the kind of their refusal: fixtures of what is carried, above all. None ends in a fault or a panic.
#[test]
fn the_accept_fixtures_are_admitted_where_nothing_is_carried() {
    let twins: Vec<(String, String)> =
        (twins(&antt_root().join("fixtures/surface/accept")).into_iter()).collect();
    assert!(
        twins.len() >= 300,
        "{} twins were made: has the fixtures' form moved?",
        twins.len()
    );
    let refused: BTreeMap<String, String> =
        (rows(&antt_root().join("fixtures/calls/TWINS-REFUSED.tsv")).into_iter())
            .map(|r| (r[0].clone(), r[1].clone()))
            .collect();
    // (the table was written with the names that `twins.py` gave)
    let unknown: Vec<_> = (refused.keys())
        .filter(|it| !twins.iter().any(|(twin, _)| twin == *it))
        .collect();
    assert!(unknown.is_empty(), "no twin was made of {unknown:?}");
    let workers = 8;
    let wrong: Vec<String> = std::thread::scope(|s| {
        let handles: Vec<_> = (0..workers)
            .map(|w| {
                let (twins, refused) = (&twins, &refused);
                s.spawn(move || {
                    let mut wrong = Vec::new();
                    for (twin, text) in twins.iter().skip(w).step_by(workers) {
                        let says = verdict(&scratch(&format!("twin-{w}")), text);
                        let listed = refused.get(twin).map(String::as_str);
                        if says != "accept" && Some(says.as_str()) != listed {
                            wrong.push(format!("{twin}: antt says `{says}`; listed: {listed:?}"));
                        }
                    }
                    wrong
                })
            })
            .collect();
        (handles.into_iter())
            .flat_map(|h| h.join().expect("a worker"))
            .collect()
    });
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}
