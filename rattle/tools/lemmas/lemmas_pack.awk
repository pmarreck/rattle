# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only

# @big_o {"function":"lemmas.pack.fail","id":"pack_error","n":"message bytes","work":"bytes written","model":"O(n)"}
function fail(reason) {
    print "Packing lemma sources: " reason > "/dev/stderr"
    exit 1
}

# @big_o {"function":"lemmas.pack","id":"pack_runfiles","n":"source and path bytes","work":"bytes read","model":"O(n)"}
# Keep logical names when following file links. NULs separate path, byte count and source.
BEGIN {
    if (!("version" in PROCINFO)) fail("requires GNU awk")
    if (ENVIRON["LC_ALL"] != "C") fail("requires LC_ALL=C for byte counts")
    while ((more = getline path < ARGV[1]) > 0) {
        if (path !~ /^(compiler|tools)\//) fail("unexpected path " path)
        if (seen[path]++) fail("duplicate path " path)
        RS = "\0"
        body = ""
        status = getline body < path
        if (status < 0) fail(path ": " ERRNO)
        if (status && RT != "") fail("NUL in " path)
        if (close(path)) fail("cannot close " path)
        printf "%s\0%d\0%s\0", path, length(body), body
        RS = "\n"
    }
    if (more) fail(ARGV[1] ": " ERRNO)
    if (!length(seen)) fail("empty path list")
    exit
}
