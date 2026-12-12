#!/bin/sh
# Xcode Cloud post-clone hook: runs on Apple's macOS CI builders after the
# repo is cloned, before the workflow builds. Keep it fast and honest —
# FreeReel has no CocoaPods/Carthage dependencies to install.
set -e

echo "== FreeReel Xcode Cloud post-clone =="
xcodebuild -version || true
swiftc --version || true
xcodebuild -list -project FreeReel.xcodeproj || true
echo "Post-clone checks done. Xcode Cloud will build scheme 'FreeReel'."
