# Implementation Plan: iOS XCFramework Build Script

## Overview

实现 `scripts/build-ios.sh` 构建脚本，将 liboqs C 库编译为 iOS XCFramework。脚本参考已有的 `scripts/build-android.sh` 风格，使用 `.CMake/apple.cmake` 工具链进行交叉编译，支持 iOS 真机 arm64、模拟器 arm64 和 x86_64 三个目标平台。

## Tasks

- [x] 1. Create the build script with entry point, help, and argument parsing
  - [x] 1.1 Create `scripts/build-ios.sh` with shebang, `set -e`, and `show_help()` function
    - Add `#!/bin/bash` and `set -e`
    - Implement `show_help()` displaying usage for `-b`, `-d`, `-o`, `-f`, `-h` options
    - Handle `-h` / `--help` to call `show_help` and exit
    - Ensure the script `cd`s to the project root (same pattern as `build-android.sh`)
    - _Requirements: 1.1, 1.3, 1.4_

  - [x] 1.2 Implement argument parsing with `getopts` and default values
    - Parse `-b` (build dir, default `build-ios`), `-d` (deployment target, default `13.0`), `-o` (output dir, default = build dir), `-f` (extra CMake flags)
    - Set default values before parsing
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6_

  - [x] 1.3 Implement environment checks for `cmake` and `xcodebuild`
    - Use `command -v` to verify both tools exist
    - Print error message and `exit 1` if either is missing
    - _Requirements: 7.1, 7.2, 7.3_

- [x] 2. Implement CMake cross-compilation and multi-architecture build
  - [x] 2.1 Implement `build_slice()` function for CMake configure and build
    - Accept platform name and build subdirectory as parameters
    - Run `cmake` with toolchain file `.CMake/apple.cmake`, `-DPLATFORM`, `-DDEPLOYMENT_TARGET`, `-DOQS_USE_OPENSSL=OFF`, `-DOQS_BUILD_ONLY_LIB=ON`, `-DCMAKE_BUILD_TYPE=Release`, `-DOQS_DIST_BUILD=OFF`, and `$EXTRAFLAGS`
    - Use Unix Makefiles generator (`-G "Unix Makefiles"`)
    - Run `cmake --build` to compile
    - _Requirements: 2.3, 3.1, 3.2, 3.3, 3.4, 3.5_

  - [x] 2.2 Implement clean, then build all three architecture slices
    - Clean previous build artifacts (remove build dir if exists)
    - Call `build_slice OS64 device-arm64` for iOS device
    - Call `build_slice SIMULATORARM64 simulator-arm64` for simulator arm64
    - Call `build_slice SIMULATOR64 simulator-x86_64` for simulator x86_64
    - Print stage description before each build step
    - _Requirements: 1.2, 2.1, 2.2, 2.4, 2.5, 6.1, 6.4_

- [x] 3. Checkpoint - Ensure script structure is correct
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. Implement lipo merge, header copy, and XCFramework packaging
  - [x] 4.1 Implement `lipo` merge for simulator universal binary
    - Create `simulator-universal/lib/` directory
    - Run `lipo -create` to merge simulator-arm64 and simulator-x86_64 `liboqs.a` into universal binary
    - Print stage description before lipo step
    - _Requirements: 2.5, 6.1_

  - [x] 4.2 Copy public headers to each slice's include directory
    - Copy `include/oqs/` headers from build output to `device-arm64-headers/include/oqs/` and `simulator-universal/include/oqs/`
    - _Requirements: 4.2, 4.4_

  - [x] 4.3 Implement `xcodebuild -create-xcframework` packaging
    - Remove existing `liboqs.xcframework` if present
    - Call `xcodebuild -create-xcframework` with `-library` and `-headers` for device slice and simulator-universal slice
    - Output the final XCFramework path on success
    - _Requirements: 4.1, 4.2, 4.3, 6.2_

  - [x] 4.4 Write a smoke test script to validate the build output
    - Verify `liboqs.xcframework` directory exists
    - Verify it contains both `ios-arm64` and `ios-arm64_x86_64-simulator` slices
    - Verify header files are present in the framework
    - _Requirements: 4.3, 4.4_

- [x] 5. Add build logging and make script executable
  - [x] 5.1 Add stage logging messages throughout the script
    - Print clear messages at: environment check, each slice build, lipo merge, header copy, xcframework packaging
    - Print final success message with XCFramework output path
    - _Requirements: 6.1, 6.2, 6.3_

  - [x] 5.2 Set executable permission on `scripts/build-ios.sh`
    - Run `chmod +x scripts/build-ios.sh`
    - _Requirements: 1.1_

- [x] 6. Final checkpoint - Review complete script
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- The script follows the same style and structure as `scripts/build-android.sh`
- All CMake cross-compilation uses the existing `.CMake/apple.cmake` toolchain
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
