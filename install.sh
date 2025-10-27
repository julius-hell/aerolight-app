#!/bin/bash

# Install script for aerolight-app
# Builds and installs the app to /Applications

set -e

echo "🚀 Building and installing aerolight-app..."

# Build the app
./build.sh

# Install to Applications
echo ""
echo "📦 Installing to /Applications..."
cp -R build/Build/Products/Release/aerolight-app.app /Applications/

echo ""
echo "✅ Installation complete!"
echo "🎉 You can now run aerolight-app from /Applications/aerolight-app.app"
echo ""
echo "To launch it:"
echo "   open /Applications/aerolight-app.app"
