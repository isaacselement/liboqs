#!/bin/bash

# SPDX-License-Identifier: MIT

set -e

show_help() {
    echo ""
    echo " Usage: ./build-ios.sh [-b build-dir] [-d deployment-target] [-o output-dir] [-f extra-cmake-flags] [-h]"
    echo ""
    echo "   -b <dir>      Build working directory (default: build-ios)"
    echo "   -d <version>  Minimum iOS deployment version (default: 13.0)"
    echo "   -o <dir>      XCFramework output directory (default: same as build dir)"
    echo "   -f <flags>    Extra CMake configuration flags"
    echo "   -t            Run smoke test to validate the XCFramework output"
    echo "   -h / --help   Show this help message and exit"
    echo ""
    exit 0
}

# If help requested, show help
for arg in "$@"
do
    if [ "$arg" == "--help" ] || [ "$arg" == "-h" ]
    then
        show_help
    fi
done

# Make sure script will work the same if called from
# root directory or scripts directory
parent_path=$( cd "$(dirname "${BASH_SOURCE[0]}")" ; pwd -P )
cd "$parent_path/.."

# Default values
BUILDDIR="build/ios"
DEPLOYMENT_TARGET="13.0"
EXTRAFLAGS=""
RUN_TEST=false

# Parse optional parameters
while getopts "b:d:o:f:t" flag
do
    case $flag in
        b) BUILDDIR=$OPTARG;;
        d) DEPLOYMENT_TARGET=$OPTARG;;
        f) EXTRAFLAGS="$OPTARG";;
        t) RUN_TEST=true;;
        *) exit 1
    esac
done

# Environment checks
echo "Checking build environment..."
if ! command -v cmake &> /dev/null; then
    echo "Error: cmake is not installed or not in PATH"
    exit 1
fi

if ! command -v xcodebuild &> /dev/null; then
    echo "Error: xcodebuild is not installed or not in PATH"
    exit 1
fi

# Build a single architecture slice
# $1 = PLATFORM value (e.g., OS64, SIMULATORARM64, SIMULATOR64)
# $2 = build subdirectory name (e.g., device-arm64, simulator-arm64, simulator-x86_64)
build_slice() {
    local platform=$1
    local subdir=$2

    cmake -G "Unix Makefiles" \
        -DCMAKE_TOOLCHAIN_FILE=.CMake/apple.cmake \
        -DPLATFORM=$platform \
        -DDEPLOYMENT_TARGET=$DEPLOYMENT_TARGET \
        -DOQS_USE_OPENSSL=OFF \
        -DOQS_BUILD_ONLY_LIB=ON \
        -DCMAKE_BUILD_TYPE=Release \
        -DOQS_DIST_BUILD=OFF \
        $EXTRAFLAGS \
        -B "$BUILDDIR/$subdir" \
        -S .

    cmake --build "$BUILDDIR/$subdir"
}

# Clean previous build artifacts
if [ -d "$BUILDDIR" ]; then
    echo "Cleaning up previous build"
    rm -rf "$BUILDDIR"
fi

# Build all three architecture slices
echo "Building iOS device (arm64)..."
build_slice OS64 device-arm64

echo "Building iOS simulator (arm64)..."
build_slice SIMULATORARM64 simulator-arm64

echo "Building iOS simulator (x86_64)..."
build_slice SIMULATOR64 simulator-x86_64

# Merge simulator slices into universal binary
echo "Merging simulator slices into universal binary..."
mkdir -p "$BUILDDIR/simulator-universal/lib"
lipo -create \
    "$BUILDDIR/simulator-arm64/lib/liboqs.a" \
    "$BUILDDIR/simulator-x86_64/lib/liboqs.a" \
    -output "$BUILDDIR/simulator-universal/lib/liboqs.a"

# Copy public headers to each slice's include directory
echo "Copying headers..."
mkdir -p "$BUILDDIR/device-arm64-headers/include"
cp -r "$BUILDDIR/device-arm64/include/oqs" "$BUILDDIR/device-arm64-headers/include/oqs"
mkdir -p "$BUILDDIR/simulator-universal/include"
cp -r "$BUILDDIR/device-arm64/include/oqs" "$BUILDDIR/simulator-universal/include/oqs"

# Create XCFramework
echo "Creating XCFramework..."
rm -rf "$BUILDDIR/liboqs.xcframework"
xcodebuild -create-xcframework \
    -library "$BUILDDIR/device-arm64/lib/liboqs.a" \
    -headers "$BUILDDIR/device-arm64-headers/include" \
    -library "$BUILDDIR/simulator-universal/lib/liboqs.a" \
    -headers "$BUILDDIR/simulator-universal/include" \
    -output "$BUILDDIR/liboqs.xcframework"
echo "XCFramework created at: $BUILDDIR/liboqs.xcframework"

# Smoke test
if [ "$RUN_TEST" = true ]; then
    echo "Running smoke test..."
    XCFW="$BUILDDIR/liboqs.xcframework"
    [ -d "$XCFW" ] || { echo "FAIL: $XCFW does not exist"; exit 1; }
    [ -d "$XCFW/ios-arm64" ] || { echo "FAIL: ios-arm64 slice not found"; exit 1; }
    [ -d "$XCFW/ios-arm64_x86_64-simulator" ] || { echo "FAIL: ios-arm64_x86_64-simulator slice not found"; exit 1; }
    HEADER_FOUND=false
    for dir in "$XCFW/ios-arm64" "$XCFW/ios-arm64_x86_64-simulator"; do
        if [ -f "$dir/Headers/oqs/oqs.h" ]; then
            HEADER_FOUND=true
            break
        fi
    done
    [ "$HEADER_FOUND" = true ] || { echo "FAIL: Headers/oqs/oqs.h not found in any slice"; exit 1; }
    echo "Smoke test passed"
fi
