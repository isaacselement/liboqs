#!/bin/bash

BUILD_BASE_DIR="build/ios-toolchain"
BUILD_OUT_DIR="$BUILD_BASE_DIR/out/"

IN_LIBOQS=lib/Release/liboqs.a

set -e

parent_path=$( cd "$(dirname "${BASH_SOURCE[0]}")" ; pwd -P )
cd "$parent_path/.."

rm -rf $BUILD_BASE_DIR
mkdir -p $BUILD_OUT_DIR

echo -e "🌏 Working dir is: $(pwd)"

sleep 2


# liboqs for iphoneos
echo "=> Build liboqs-iphoneos.a"
BUILDDIR="$BUILD_BASE_DIR/iphoneos/"
echo "=> Build directory: $BUILDDIR"
cmake -B "$BUILDDIR" -G Xcode -DOQS_USE_OPENSSL=OFF -DOQS_BUILD_ONLY_LIB=ON -DOQS_DIST_BUILD=ON -DOQS_MINIMAL_BUILD="KEM_kyber_1024;" -DCMAKE_TOOLCHAIN_FILE=.CMake/toolchain_ios.cmake -DPLATFORM=OS64
cmake --build "$BUILDDIR" --config Release

OUT_LIBOQS=$BUILD_OUT_DIR/liboqs-iphoneos.a
echo "=> Copy liboqs.a to ${OUT_LIBOQS}"
cp -f $BUILDDIR/$IN_LIBOQS $OUT_LIBOQS
echo -e "✅ => Build completed for ${OUT_LIBOQS}\n\n"


# liboqs for iphonesimulator-arm64
echo "=> Build liboqs-iphonesimulator-arm64.a"
BUILDDIR="$BUILD_BASE_DIR/iphonesimulator-arm64/"
echo "=> Build directory: $BUILDDIR"
cmake -B "$BUILDDIR" -G Xcode -DOQS_USE_OPENSSL=OFF -DOQS_BUILD_ONLY_LIB=ON -DOQS_DIST_BUILD=ON -DOQS_MINIMAL_BUILD="KEM_kyber_1024;" -DCMAKE_TOOLCHAIN_FILE=.CMake/toolchain_ios.cmake -DPLATFORM=SIMULATORARM64
cmake --build "$BUILDDIR" --config Release

OUT_LIBOQS=$BUILD_OUT_DIR/iphonesimulator-arm64.a
echo "=> Copy liboqs.a to ${OUT_LIBOQS}"
cp -f $BUILDDIR/$IN_LIBOQS $OUT_LIBOQS
echo -e "✅ => Build completed for ${OUT_LIBOQS}\n\n"


# liboqs for iphonesimulator-x86_64
echo "=> Build liboqs-iphonesimulator-x86_64.a"
BUILDDIR="$BUILD_BASE_DIR/iphonesimulator-x86_64/"
echo "=> Build directory: $BUILDDIR"
cmake -B "$BUILDDIR" -G Xcode -DOQS_USE_OPENSSL=OFF -DOQS_BUILD_ONLY_LIB=ON -DOQS_DIST_BUILD=ON -DOQS_MINIMAL_BUILD="KEM_kyber_1024;" -DCMAKE_TOOLCHAIN_FILE=.CMake/toolchain_ios.cmake -DPLATFORM=SIMULATOR64
cmake --build "$BUILDDIR" --config Release

OUT_LIBOQS=$BUILD_OUT_DIR/iphonesimulator-x86_64.a
echo "=> Copy liboqs.a to ${OUT_LIBOQS}"
cp -f $BUILDDIR/$IN_LIBOQS $OUT_LIBOQS
echo -e "✅ => Build completed for ${OUT_LIBOQS}\n\n"


# Create XCFramework
echo "=> Merging simulator slices into universal binary..."
mkdir -p "$BUILD_OUT_DIR/simulator-universal"
lipo -create \
    "$BUILD_OUT_DIR/iphonesimulator-arm64.a" \
    "$BUILD_OUT_DIR/iphonesimulator-x86_64.a" \
    -output "$BUILD_OUT_DIR/simulator-universal/liboqs.a"

echo "=> Copying headers..."
HEADERS_DIR="$BUILD_BASE_DIR/iphoneos/include"
DEVICE_HEADERS="$BUILD_OUT_DIR/device-headers/include"
SIMULATOR_HEADERS="$BUILD_OUT_DIR/simulator-headers/include"
mkdir -p "$DEVICE_HEADERS"
mkdir -p "$SIMULATOR_HEADERS"
cp -r "$HEADERS_DIR/oqs" "$DEVICE_HEADERS/oqs"
cp -r "$HEADERS_DIR/oqs" "$SIMULATOR_HEADERS/oqs"

echo "=> Creating XCFramework..."
XCFRAMEWORK_PATH="$BUILD_OUT_DIR/liboqs.xcframework"
rm -rf "$XCFRAMEWORK_PATH"
xcodebuild -create-xcframework \
    -library "$BUILD_OUT_DIR/liboqs-iphoneos.a" \
    -headers "$DEVICE_HEADERS" \
    -library "$BUILD_OUT_DIR/simulator-universal/liboqs.a" \
    -headers "$SIMULATOR_HEADERS" \
    -output "$XCFRAMEWORK_PATH"
echo -e "✅ => XCFramework created at: $XCFRAMEWORK_PATH\n"


echo "=> BUILD SUCCESSFUL"
