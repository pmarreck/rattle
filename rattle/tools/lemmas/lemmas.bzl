# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only

"""Bundle the declared compiler and tools files for lemmas_test."""

# @big_o {"function":"_lemma_sources","id":"lemma_source_manifest","n":"input path bytes","work":"path bytes written","model":"O(n)"}
def _lemma_sources(ctx):
    names = ctx.actions.declare_file("lemmas.names")
    sources = ctx.actions.declare_file("lemmas.sources")
    paths = [file.path for file in ctx.files.srcs]
    ctx.actions.write(names, "\n".join(paths) + "\n")
    # The build action reads each source, outside the test timeout. It has no separate timeout.
    # The timed test still checks every record, including its path and byte length.
    ctx.actions.run_shell(
        inputs = ctx.files.srcs + [ctx.file._pack, names],
        outputs = [sources],
        arguments = [ctx.file._pack.path, names.path, sources.path],
        command = 'LC_ALL=C gawk -f "$1" "$2" >"$3"',
        use_default_shell_env = True,
        mnemonic = "PackLemmaSources",
    )
    return [DefaultInfo(files = depset([names, sources]))]

lemma_sources = rule(
    implementation = _lemma_sources,
    attrs = {
        "srcs": attr.label_list(mandatory = True),
        "_pack": attr.label(default = ":lemmas_pack.awk", allow_single_file = True),
    },
)
