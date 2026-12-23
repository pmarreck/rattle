# Offline ELM_HOME builder for the Rattle Show-and-Tell Elm site.
# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only
{ pkgs, elm, projects, extraSources ? [ ] }:
let
  inherit (pkgs) lib;

  pinnedBy = manifest:
    lib.foldl' (acc: section: acc // ((manifest.${section.name} or { }).${section.kind} or { })) { } [
      { name = "dependencies"; kind = "direct"; }
      { name = "dependencies"; kind = "indirect"; }
      { name = "test-dependencies"; kind = "direct"; }
      { name = "test-dependencies"; kind = "indirect"; }
    ];

  checkProject = { elmJson, sources }:
    let
      manifest = builtins.fromJSON (builtins.readFile elmJson);
      wanted = pinnedBy manifest;
      have = lib.mapAttrs (_: info: info.version) sources;
    in
    if manifest."elm-version" != elm.version then
      throw "${toString elmJson} asks for Elm ${manifest."elm-version"}, but nixpkgs provides ${elm.version}."
    else if wanted != have then
      throw "The elm-srcs.nix beside ${toString elmJson} does not match it."
    else
      sources;

  merge = acc: sources:
    acc // lib.mapAttrs
      (name: info:
        if acc ? ${name} && acc.${name}.version != info.version then
          throw "Elm package ${name} is pinned at both ${acc.${name}.version} and ${info.version}."
        else
          info)
      sources;

  packages = lib.foldl' merge { } (map checkProject projects ++ extraSources);

  registryDat = pkgs.runCommand "elm-registry.dat" { nativeBuildInputs = [ pkgs.elm2nix ]; } ''
    cp ${pkgs.writeText "elm.json" (builtins.toJSON {
      type = "application";
      "source-directories" = [ "src" ];
      "elm-version" = elm.version;
      dependencies = { direct = lib.mapAttrs (_: info: info.version) packages; indirect = { }; };
      "test-dependencies" = { direct = { }; indirect = { }; };
    })} elm.json
    elm2nix snapshot
    cp registry.dat "$out"
  '';
in
pkgs.elmPackages.fetchElmDeps {
  elmPackages = packages;
  elmVersion = elm.version;
  inherit registryDat;
}
