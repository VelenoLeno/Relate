#!/bin/bash
set -euo pipefail

relate_root="$(cd "$(dirname "$0")/.." && pwd)"
relate_checks_dir="$(mktemp -d "${TMPDIR:-/tmp}/relate-emotional-tank.XXXXXX")"
trap 'rm -rf "$relate_checks_dir"' EXIT

xcrun swiftc -parse-as-library \
    -module-cache-path "$relate_checks_dir/module-cache" \
    "$relate_root/Relate/Models/RelationshipModels.swift" \
    "$relate_root/Relate/Services/RelationshipStore.swift" \
    "$relate_root/Tests/EmotionalTankChecks.swift" \
    -o "$relate_checks_dir/checks"
"$relate_checks_dir/checks"
