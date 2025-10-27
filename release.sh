#!/bin/bash

# Release script for aerolight-app
# Builds the app, creates a zip, and creates a GitHub release

set -e

# Configuration
VERSION="1.0.0"  # Update this for each release
APP_NAME="aerolight-app"
SCHEME="aerolight-app"
PROJECT="aerolight-app.xcodeproj"
CONFIGURATION="Release"

# Derived paths
BUILD_DIR="./build"
RELEASE_DIR="./release"
APP_PATH="${BUILD_DIR}/Build/Products/${CONFIGURATION}/${APP_NAME}.app"
ZIP_NAME="${APP_NAME}-${VERSION}.zip"
ZIP_PATH="${RELEASE_DIR}/${ZIP_NAME}"

echo "🚀 Building ${APP_NAME} version ${VERSION}..."
echo ""

# Clean previous builds
echo "🧹 Cleaning previous builds..."
rm -rf "${BUILD_DIR}"
rm -rf "${RELEASE_DIR}"
mkdir -p "${RELEASE_DIR}"

# Build the app
echo ""
echo "🔨 Building the app..."
xcodebuild -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -configuration "${CONFIGURATION}" \
    -derivedDataPath "${BUILD_DIR}" \
    clean build

# Check if build was successful
if [ ! -d "${APP_PATH}" ]; then
    echo "❌ Build failed! App not found at ${APP_PATH}"
    exit 1
fi

echo ""
echo "✅ Build successful!"
echo "📦 App location: ${APP_PATH}"

# Create zip file
echo ""
echo "📦 Creating zip archive..."
cd "${BUILD_DIR}/Build/Products/${CONFIGURATION}"
zip -r -y "../../../../${ZIP_PATH}" "${APP_NAME}.app"
cd - > /dev/null

echo ""
echo "✅ Zip created: ${ZIP_PATH}"
echo "📊 Zip size: $(du -h "${ZIP_PATH}" | cut -f1)"

# Get the absolute path for the zip
ABS_ZIP_PATH="$(cd "$(dirname "${ZIP_PATH}")" && pwd)/$(basename "${ZIP_PATH}")"

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✨ Release ${VERSION} is ready!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📦 Files created:"
echo "   App:  ${APP_PATH}"
echo "   Zip:  ${ABS_ZIP_PATH}"
echo ""
echo "To create a GitHub release, run:"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "gh release create v${VERSION} \\"
echo "  \"${ABS_ZIP_PATH}\" \\"
echo "  --title \"${APP_NAME} v${VERSION}\" \\"
echo "  --notes \"Release notes for version ${VERSION}\""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Or run this script with '--release' flag to automatically create the release:"
echo "  ./release.sh --release"
echo ""

# If --release flag is provided, create GitHub release
if [ "$1" == "--release" ]; then
    echo "🚀 Creating GitHub release..."
    echo ""
    
    # Check if gh CLI is installed
    if ! command -v gh &> /dev/null; then
        echo "❌ GitHub CLI (gh) is not installed."
        echo "Install it with: brew install gh"
        exit 1
    fi
    
    # Check if user is authenticated
    if ! gh auth status &> /dev/null; then
        echo "❌ Not authenticated with GitHub CLI."
        echo "Run: gh auth login"
        exit 1
    fi
    
    # Create the release
    gh release create "v${VERSION}" \
        "${ABS_ZIP_PATH}" \
        --title "${APP_NAME} v${VERSION}" \
        --notes "Release version ${VERSION}

## Installation

1. Download the zip file below
2. Unzip the archive
3. Move ${APP_NAME}.app to your Applications folder
4. Launch the app

## Changes

- Add your release notes here

## Requirements

- macOS 14.0 or later
- AeroSpace window manager installed"
    
    echo ""
    echo "✅ GitHub release v${VERSION} created successfully!"
    echo ""
fi
