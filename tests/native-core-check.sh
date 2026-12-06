#!/bin/zsh
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mktemp -d)"
cp "$root/tests/native-core-check.swift" "$out/main.swift"
swiftc -o "$out/check" "$root/Shared/Model.swift" "$root/Shared/Core.swift" "$out/main.swift"
"$out/check" "$root/tests/fixtures/demo-journal.json"
rm -rf "$out"
