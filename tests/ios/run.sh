#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
build_dir=$(mktemp -d)
trap 'rm -rf "$build_dir"' EXIT

mkdir -p "$build_dir/Sources/PcmPlaybackCore" "$build_dir/Tests/PcmPlaybackTests"
cp "$root/tests/ios/Package.swift" "$build_dir/"
cp "$root/ios/PcmPlayback.swift" "$build_dir/Sources/PcmPlaybackCore/"
cp "$root/tests/ios/PcmPlaybackTests.swift" "$build_dir/Tests/PcmPlaybackTests/"
swift test --package-path "$build_dir"
