{ pkgs }:
# Verified locally against the two clean reference builds of 3237c149.
# The seed has no dependency on current compiler sources. The recursive
# store hash covers executable mode as well as contents.
{
  hash = pkgs.lib.removeSuffix "\n" (builtins.readFile ./seed.sha256);
  binary = pkgs.requireFile {
    name = "rattle";
    hashMode = "recursive";
    hash = "sha256-AplOPSIjayS43J5r89wmaBGymRMYhSkt/tMDJL/r4qQ=";
    meta.license = pkgs.lib.licenses.asl20;
    message = "No local Rattle seed. Run ./build --reference, or use ./build for automatic fallback.";
  };
}
