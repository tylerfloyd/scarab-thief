#!/bin/sh
# Compiles the Blood rules for Apple TV and copies the shared art. Run before building in Xcode.
set -e
cd "$(dirname "$0")/.."
for p in appletvos:arm64-apple-tvos17.0 appletvsimulator:arm64-apple-tvos17.0-simulator; do
  out="apple-tv/engine/${p%%:*}"
  mkdir -p "$out"
  blood build tomb.root --target "${p#*:}" --emit staticlib --emit-header "$out/tomb.h" -o "$out/libtomb.a"
done
cp art.js apple-tv/ScarabThief/art.js
