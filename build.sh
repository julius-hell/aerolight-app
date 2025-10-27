#!/bin/bash

# Build script for aerolight-app
# This creates a release build of the app

set -e

echo "🚀 Building aerolight-app..."

# Build the app for release
xcodebuild -project aerolight-app.xcodeproj \
    -scheme aerolight-app \
    -configuration Release \
    -derivedDataPath ./build \
    clean build

echo ""
echo "✅ Build complete!"
echo ""
echo "📦 Your .app is located at:"
echo "   $(pwd)/build/Build/Products/Release/aerolight-app.app"
echo ""
echo "To install it to your Applications folder, run:"
echo "   cp -R build/Build/Products/Release/aerolight-app.app /Applications/"
