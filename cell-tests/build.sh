#!/bin/bash
# Builds cell.ghul for llvm as the first cell of a session, with this
# repository's core and runtime sources, as ghūl's cell scenarios build the
# runtime. Only the compiler runs: what is checked is that every part of the
# library a cell keeps generates code.
#
# usage: cell-tests/build.sh
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

{
    echo "--library-source"
    echo "ghul-runtime@$(tr -d '[:space:]' < "$root/VERSION")=$root"
    (cd "$root" && find ghul-core/src ghul-runtime/src -name '*.ghul' | sort | sed "s#^#$root/#")
} > "$work/libraries.rsp"

cd "$root"
dotnet ghul-compiler --target llvm --cell-link 0 --llvm-output "$work/cell.ll" --llvm-no-link \
    -o "$work/cell.out" cell-tests/cell.ghul "@$work/libraries.rsp"
