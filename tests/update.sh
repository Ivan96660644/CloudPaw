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
precondition(release.zip.absoluteString=="https://github.com/Ivan96660644/CloudPaw/releases/latest/download/CloudPaw-macOS.zip")
if let expected=ProcessInfo.processInfo.environment["EXPECT_RELEASE_TAG"] {precondition(release.tag==expected)}
let wrongTag:[String:Any]=["tag_name":"v10.0.0","assets":[["state":"uploaded","browser_download_url":"https://github.com/Ivan96660644/CloudPaw/releases/download/v9.0.0/CloudPaw-macOS.zip"]]]
precondition(PublishedRelease(try! JSONSerialization.data(withJSONObject:wrongTag)) == nil)
print(release.tag,release.zip)
SWIFT
} > "$tmp/check.swift"
swift -module-cache-path "$TMPDIR/CloudPawModules" "$tmp/check.swift"
