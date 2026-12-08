#!/bin/bash
# A release build shaped by a run of the game (profile-guided optimization),
# cross-built from Linux with cargo-xwin (idea from lennix1337/butucas-build):
#   scripts/pgo.sh train   the instrumented larp.exe (slower in the game), in $PGO/train;
#                          run it with LLVM_PROFILE_FILE=<folder>\larp-%p.profraw and play
#                          a few minutes; the counters are written every 20 s
#   scripts/pgo.sh use     merges $PGO/raw/*.profraw and builds the optimized exe in $PGO/use
# CPU (x86-64-v3, AVX2) is the oldest processor the exe starts on; the title needs AVX2 already.
set -eu
cd "$(dirname "$0")/.."
PGO=${PGO:-$HOME/larp-pgo}; mkdir -p "$PGO/raw"
CPU=${CPU:-x86-64-v3}
TRIPLE=x86_64-pc-windows-msvc
PROFDATA="$(rustc --print sysroot)/lib/rustlib/x86_64-unknown-linux-gnu/bin/llvm-profdata"
case "${1:-}" in
train)
    # The instrumented exe writes to the path it is given at run time
    # (LLVM_PROFILE_FILE); the default is only a fallback.
    RUSTFLAGS="-Ctarget-cpu=$CPU -Cprofile-generate=larp-pgo" CARGO_TARGET_DIR="$PGO/train" \
        cargo xwin build --release --locked -p larp --features pgo --target $TRIPLE
    ;;
use)
    "$PROFDATA" merge -o "$PGO/merged.profdata" "$PGO"/raw/*.profraw
    RUSTFLAGS="-Ctarget-cpu=$CPU -Cprofile-use=$PGO/merged.profdata -Cllvm-args=-pgo-warn-mismatch=false" \
        CARGO_TARGET_DIR="$PGO/use" cargo xwin build --release --locked -p larp --target $TRIPLE
    ;;
*) echo "usage: scripts/pgo.sh train|use"; exit 2 ;;
esac
