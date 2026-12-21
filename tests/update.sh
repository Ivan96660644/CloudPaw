#!/bin/zsh
set -eu
cd "${0:A:h}/.."
tmp=$(mktemp -d)
trap 'rm -f "$tmp/check.swift"; rmdir "$tmp"' EXIT
{
echo 'import Foundation'
sed -n '/^struct PublishedRelease {/,/^}/p' main.swift
cat <<'SWIFT'
let release=PublishedRelease(FileHandle.standardInput.readDataToEndOfFile())!
precondition(release.newer(than:"1.3.2"))
precondition(!release.newer(than:release.version))
precondition(!release.newer(than:"99.0.0"))
precondition(PublishedRelease(Data("{}".utf8)) == nil)
print(release.tag,release.zip)
SWIFT
} > "$tmp/check.swift"
swift -module-cache-path "$TMPDIR/CloudPawModules" "$tmp/check.swift"
