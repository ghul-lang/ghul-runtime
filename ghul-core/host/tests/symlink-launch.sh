#!/usr/bin/env bash
# The loader starts its program when launched through a symlinked directory,
# as it does when launched by its real path. A copy of it with no module
# beside it is enough to tell: once started, it fails to open the module;
# not started, it exits 0 having done nothing.
#
#   ghul-core/host/tests/symlink-launch.sh
set -euo pipefail

loader="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/loader.mjs"

scratch="$(mktemp -d)"
trap 'rm -rf "${scratch:?}"' EXIT

mkdir "$scratch/real"
cp "$loader" "$scratch/real/probe.mjs"
ln -s real "$scratch/link"

for launched in real link; do
    if output="$(node "$scratch/$launched/probe.mjs" 2>&1)"; then
        echo "symlink-launch: launched through $launched/, the loader exited 0 without starting" >&2
        exit 1
    fi

    if ! printf '%s' "$output" | grep -q 'probe\.wasm'; then
        echo "symlink-launch: launched through $launched/, the loader failed without looking for its module:" >&2
        printf '%s\n' "$output" >&2
        exit 1
    fi
done

echo "symlink-launch: the loader starts through a symlinked directory"
