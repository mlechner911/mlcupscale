#!/bin/bash

# Create a complete Windows installer for MLC Upscale 
# This script prepares all necessary files for packaging

set -e

echo "Creating complete Windows installer package for MLC Upscale..."

VERSION=$(cat VERSION)
BUILD_DIR="build"
DROPZONE="/mnt/data2tb/dropzone"

# Ensure directories exist
mkdir -p "$BUILD_DIR" "$DROPZONE"

echo "[1/3] Building all required Windows binaries..."

# Build Windows server and client binaries (if they don't exist yet)
if [ ! -f "$BUILD_DIR/upscale-server-windows-amd64.exe" ]; then
    echo "Building Windows server binary..."
    GOOS=windows GOARCH=amd64 go build \
        -ldflags="-s -w -X upscale-service/internal/version.Version=$VERSION" \
        -o "$BUILD_DIR/upscale-server-windows-amd64.exe" ./cmd/server
fi

if [ ! -f "$BUILD_DIR/upscale-client-windows-amd64.exe" ]; then
    echo "Building Windows client binary..."
    GOOS=windows GOARCH=amd64 go build \
        -ldflags="-s -w -X upscale-service/internal/version.Version=$VERSION" \
        -o "$BUILD_DIR/upscale-client-windows-amd64.exe" ./cmd/client
fi

echo "[2/3] Preparing application files..."

# Copy required binaries
mkdir -p "$BUILD_DIR/extracted"

# Server binary
cp "$BUILD_DIR/upscale-server-windows-amd64.exe" "$BUILD_DIR/extracted/"

# Client binary  
cp "$BUILD_DIR/upscale-client-windows-amd64.exe" "$BUILD_DIR/extracted/"

# CLI binary (for standalone usage)
cp "$BUILD_DIR/mlcupscale-cli-windows.exe" "$BUILD_DIR/extracted/"

# Engine binary
if [ ! -f "bin/realesrgan-ncnn-vulkan.exe" ]; then
    echo "Downloading Windows engine binary..."
    mkdir -p bin
    wget -O bin/realesrgan-ncnn-vulkan.exe \
        "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0/realesrgan-ncnn-vulkan-20220424-windows.zip"
    unzip -oq bin/realesrgan-ncnn-vulkan.exe -d /tmp/temp_engine
    cp /tmp/temp_engine/realesrgan-ncnn-vulkan.exe bin/
    rm -rf /tmp/temp_engine
fi

cp "bin/realesrgan-ncnn-vulkan.exe" "$BUILD_DIR/extracted/"

# Configuration files
mkdir -p "$BUILD_DIR/extracted/config"
cp config/config.windows.yaml "$BUILD_DIR/extracted/config/"

# Models (copy all available models)
mkdir -p "$BUILD_DIR/extracted/models"
cp -r models/. "$BUILD_DIR/extracted/models/"

echo "[3/3] Copying files to dropzone..."

# Final copy to dropzone
cp "$BUILD_DIR/extracted/"* "$DROPZONE/"
echo "✅ Files copied to $DROPZONE"

echo ""
echo "Windows installer package ready in $DROPZONE"
echo "Files included:"
ls -lh "$DROPZONE" | head -20