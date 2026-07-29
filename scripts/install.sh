#!/bin/sh
set -e
cd "$(dirname "$0")/.."
xcodebuild -project Patter.xcodeproj -scheme Patter -configuration Release -derivedDataPath build clean build
rm -rf /Applications/Patter.app
cp -R build/Build/Products/Release/Patter.app /Applications/
echo "Installed to /Applications/Patter.app"
