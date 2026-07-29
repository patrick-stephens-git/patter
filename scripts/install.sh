#!/bin/sh
set -e
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
	echo "xcodegen is required but not installed. Install it with: brew install xcodegen" >&2
	exit 1
fi

xcodegen generate
xcodebuild -project Patter.xcodeproj -scheme Patter -configuration Release -derivedDataPath build clean build
rm -rf /Applications/Patter.app
cp -R build/Build/Products/Release/Patter.app /Applications/
echo "Installed to /Applications/Patter.app"
