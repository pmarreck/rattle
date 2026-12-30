# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0
# Adapted from lemmas_test.sh in this fork to check each file in a stream.

# @big_o {"function":"lemmas.scan.fail","id":"scan_error","n":"message bytes","work":"bytes written","model":"O(n)"}
function fail(reason) {
    print "Checking lemma sources: " reason > "/dev/stderr"
    exit 1
}

# @big_o {"function":"lemmas.scan","id":"scan_runfiles","n":"source bytes","m":"total bytes of all directory prefixes and paths","work":"bytes examined","model":"O(n+m)","basis":"expected"}
# Validate the stream against the declared paths. The separate checkout scan catches missing groups.
BEGIN {
    if (!("version" in PROCINFO)) fail("requires GNU awk")
    if (ENVIRON["LC_ALL"] != "C") fail("requires LC_ALL=C for byte counts")
    panic = "compiler/antt/specs/Panics.antt"
    while ((more = getline file < ARGV[1]) > 0) {
        if (file !~ /^(compiler|tools)\//) fail("unexpected path " file)
        if (seen[file]++) fail("duplicate path " file)
        folder = file
        while (sub(/\/[^/]+$/, "", folder) && !(folder in dirs)) dirs[folder] = 1
        RS = "\0"
        if ((getline path < ARGV[2]) != 1 || path != file || RT != RS ||
            (getline size < ARGV[2]) != 1 || size !~ /^[0-9]+$/ || RT != RS ||
            (getline body < ARGV[2]) != 1 || length(body) != size || RT != RS)
            fail("missing or malformed record for " file)
        RS = "\n"

        if (file ~ /\/BUILD\.bazel$/) {
            if (match(body, /(^|\n)    name = "(\w+)",/, m))
                crate[substr(file, 1, length(file)-12)] = m[2]
        }
        if (file ~ /^compiler\/antt\/(accepted\/)?lemmas\// ||
            (file ~ /^compiler\/antt\/specs\// && body ~ /\yaccept\y/) ||
            (file ~ /^compiler\/antt\/accepted\/specs\// && body ~ /\ymod /))
            print file > "passing"

        if (file !~ /\.(rt|antt)$/) continue
        if (file == panic) printf "%s", body > "marker"
        else if (index(body, "AnttMayPanic") && body ~ /\yAnttMayPanic( :| =|[,}][^\n]* as )|as AnttMayPanic/)
            print file > "others"

        if (file ~ /\/specs\/Lemmas.*\.antt$/) {
            count = split(body, lines, "\n")
            for (i = 1; i <= count; i++)
                if (lines[i] !~ /^((pub )?mod \w+|mod \w+ \{[^{}]*\} where|--.*|)$/) {
                    parent[file] = 1
                    break
                }
        }
        if (file !~ /\/examples\// && (file ~ /\.rt$/ || file ~ /\/specs\/.*\.antt$/) && index(body, "Lemmas"))
            print body > "trusted"
    }
    if (more) fail(ARGV[1] ": " ERRNO)
    if (!("compiler/antt/accepted/specs" in dirs)) fail("missing compiler/antt/accepted/specs")
    if (!(panic in seen)) fail("missing " panic)
    if ((getline extra < ARGV[2]) != 0 || close(ARGV[2])) fail("expected end of stream")
    for (file in parent) {
        children = file
        sub(/specs\/Lemmas/, "lemmas", children)
        sub(/\.antt$/, "", children)
        if (children in dirs) print file > "parents"
    }
    for (file in seen) {
        if (file !~ /\/lemmas\/.*\.antt$/) continue
        # Each enclosing crate contributes a name, even across another lemmas/.
        rest = file
        while ((at = index(rest, "/lemmas/"))) {
            prefix = substr(file, 1, length(file) - length(rest) + at - 1)
            rest = substr(rest, at + 7)
            if (!((prefix "/BUILD.bazel") in seen) || !((prefix "/src") in dirs)) continue
            if (!(prefix in crate)) fail("no crate name in " prefix "/BUILD.bazel")
            print "Rattle." crate[prefix] ".specs.Lemmas." substr(rest, 2, length(rest) - 6) > "names"
        }
    }
    exit
}
