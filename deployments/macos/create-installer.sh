#!/bin/bash

# Create a complete macOS installer for MLC Upscale
# This script should be run on macOS after building all components

set -e

echo "Creating complete MLC Upscale macOS Installer..."

# Variables
APP_NAME="MLCupscale"
BUNDLE_ID="com.mlcupscale.app"
VERSION=$(cat ../../VERSION)
BUILD_DIR="$HOME/mlcupscale_build"
TMP_DIR="/tmp/mlcupscale_build"

# Clean build dir
rm -rf "$BUILD_DIR" "$TMP_DIR"
mkdir -p "$TMP_DIR"

echo "[1/4] Preparing source directories..."

# Create the app bundle structure first
APP_DIR="$TMP_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "[2/4] Copying core application binaries and files..."

# Copy binaries (ensure they exist)
if [ ! -f "../../build/mlcupscale-cli-macos-amd64" ]; then
    echo "Error: mlcupscale-cli-macos-amd64 not found. Run 'task build-cli' first."
    exit 1
fi

if [ ! -f "../../bin/realesrgan-ncnn-vulkan-macos" ]; then
    echo "Error: realesrgan-ncnn-vulkan-macos not found. Run 'task binaries' first."
    exit 1
fi

# Copy CLI binary  
cp "../../build/mlcupscale-cli-macos-amd64" "$MACOS_DIR/mlcupscale-cli"
chmod +x "$MACOS_DIR/mlcupscale-cli"

# Copy engine binary  
cp "../../bin/realesrgan-ncnn-vulkan-macos" "$MACOS_DIR/realesrgan-ncnn-vulkan"
chmod +x "$MACOS_DIR/realesrgan-ncnn-vulkan"

echo "[3/4] Copying models and configuration..."

# Create model directory and copy models
mkdir -p "$MACOS_DIR/models"
cp -r "../../models/." "$MACOS_DIR/models/"

# Copy config file
cp "../../config/config.yaml" "$MACOS_DIR/config.yaml"

echo "[4/4] Creating final application bundle and DMG..."

# Set up the Info.plist
cp "../macos/Info.plist" "$CONTENTS_DIR/Info.plist"

# Create DMG from the temporary app bundle
cd "$TMP_DIR"
hdiutil create -volname "$APP_NAME" \
    -srcfolder "$APP_NAME.app" \
    -ov -format UDZO \
    "$BUILD_DIR/$APP_NAME-$VERSION.dmg"

# Cleanup temporary files
rm -rf "$TMP_DIR"

echo "✅ Success! DMG created at $BUILD_DIR/$APP_NAME-$VERSION.dmg"
echo ""
echo "The installer includes:"
echo "- MLC Upscale CLI tool (mlcupscale-cli)"
echo "- Real-ESRGAN engine binary (realesrgan-ncnn-vulkan)"
echo "- All required models"
echo "- Configuration files"
echo ""
echo "To build the complete installer:"
echo "1. Build all components with 'task build-cli' and 'task binaries'"
echo "2. Run this script to create the DMG"