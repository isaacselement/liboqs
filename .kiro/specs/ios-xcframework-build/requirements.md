# 需求文档

## 简介

本功能为 liboqs（Open Quantum Safe）后量子密码学 C 库提供 iOS XCFramework 构建能力。通过一个自动化构建脚本，将 liboqs 编译为支持多架构（iOS 真机 arm64、iOS 模拟器 arm64 和 x86_64）的 XCFramework 包，方便 iOS/macOS 开发者在 Swift 或 Objective-C 项目中直接集成后量子密码算法。

## 术语表

- **Build_Script**: 用于自动化构建 iOS XCFramework 的 Shell 脚本（`scripts/build-ios.sh`）
- **XCFramework**: Apple 官方支持的多平台、多架构二进制分发格式（`.xcframework` 包）
- **iOS_Device_Slice**: 针对 iOS 真机（arm64 架构）编译的静态库切片
- **iOS_Simulator_Slice**: 针对 iOS 模拟器（arm64 和 x86_64 架构）编译的静态库切片
- **CMake_Toolchain**: 项目中已有的 Apple 平台 CMake 工具链文件（`.CMake/apple.cmake`）
- **liboqs**: Open Quantum Safe 项目的后量子密码学 C 库
- **Deployment_Target**: XCFramework 支持的最低 iOS 版本

## 需求

### 需求 1：构建脚本入口

**用户故事：** 作为 iOS 开发者，我希望有一个构建脚本可以一键生成 liboqs 的 XCFramework，以便我能快速集成后量子密码算法到 iOS 项目中。

#### 验收标准

1. THE Build_Script SHALL 位于 `scripts/build-ios.sh` 路径下，并具有可执行权限
2. WHEN 用户不带任何参数执行 Build_Script 时，THE Build_Script SHALL 使用默认配置完成构建
3. WHEN 用户通过 `-h` 或 `--help` 参数执行 Build_Script 时，THE Build_Script SHALL 输出使用说明并退出
4. THE Build_Script SHALL 在脚本开头设置 `set -e`，确保任何命令失败时立即终止执行

### 需求 2：多架构编译

**用户故事：** 作为 iOS 开发者，我希望 XCFramework 同时支持真机和模拟器架构，以便我在开发调试和发布上线时都能使用同一个框架。

#### 验收标准

1. THE Build_Script SHALL 编译 iOS 真机（arm64 架构）的 iOS_Device_Slice
2. THE Build_Script SHALL 编译 iOS 模拟器（arm64 和 x86_64 架构）的 iOS_Simulator_Slice
3. THE Build_Script SHALL 使用项目中已有的 CMake_Toolchain（`.CMake/apple.cmake`）进行交叉编译
4. WHEN 编译 iOS_Device_Slice 时，THE Build_Script SHALL 向 CMake 传递 `-DPLATFORM=OS64` 参数
5. WHEN 编译 iOS_Simulator_Slice 时，THE Build_Script SHALL 分别编译 arm64（`-DPLATFORM=SIMULATORARM64`）和 x86_64（`-DPLATFORM=SIMULATOR64`）架构，并使用 `lipo` 合并为通用二进制

### 需求 3：CMake 配置

**用户故事：** 作为 iOS 开发者，我希望构建过程使用合理的 CMake 配置，以便生成的库体积小、性能好且无不必要的依赖。

#### 验收标准

1. THE Build_Script SHALL 在 CMake 配置中设置 `-DOQS_USE_OPENSSL=OFF`，禁用 OpenSSL 依赖
2. THE Build_Script SHALL 在 CMake 配置中设置 `-DOQS_BUILD_ONLY_LIB=ON`，仅构建库文件
3. THE Build_Script SHALL 在 CMake 配置中设置 `-DCMAKE_BUILD_TYPE=Release`，使用发布模式编译
4. THE Build_Script SHALL 在 CMake 配置中设置 `-DOQS_DIST_BUILD=OFF`，针对目标架构优化
5. WHEN 用户通过 `-f` 参数传递额外 CMake 标志时，THE Build_Script SHALL 将这些标志追加到 CMake 配置命令中

### 需求 4：XCFramework 打包

**用户故事：** 作为 iOS 开发者，我希望最终产物是一个标准的 XCFramework 包，以便我可以直接拖入 Xcode 项目使用。

#### 验收标准

1. THE Build_Script SHALL 使用 `xcodebuild -create-xcframework` 命令将各架构切片打包为 XCFramework
2. THE Build_Script SHALL 将每个架构切片的静态库（`liboqs.a`）和对应的头文件目录作为输入传递给 `xcodebuild -create-xcframework`
3. WHEN 构建完成时，THE Build_Script SHALL 在输出目录下生成 `liboqs.xcframework` 包
4. THE Build_Script SHALL 将公共头文件复制到每个架构切片的 `include` 目录中，确保 XCFramework 包含完整的 API 头文件

### 需求 5：可配置参数

**用户故事：** 作为 iOS 开发者，我希望能自定义构建参数（如输出目录、最低 iOS 版本），以便适配不同项目的需求。

#### 验收标准

1. WHEN 用户通过 `-b` 参数指定构建目录时，THE Build_Script SHALL 使用该目录作为构建工作目录
2. WHEN 用户未指定构建目录时，THE Build_Script SHALL 使用 `build-ios` 作为默认构建目录
3. WHEN 用户通过 `-d` 参数指定 Deployment_Target 时，THE Build_Script SHALL 使用该值作为最低 iOS 部署版本
4. WHEN 用户未指定 Deployment_Target 时，THE Build_Script SHALL 使用 `13.0` 作为默认最低 iOS 部署版本
5. WHEN 用户通过 `-o` 参数指定输出目录时，THE Build_Script SHALL 将最终的 XCFramework 输出到该目录
6. WHEN 用户未指定输出目录时，THE Build_Script SHALL 将 XCFramework 输出到构建目录下

### 需求 6：构建过程日志与错误处理

**用户故事：** 作为 iOS 开发者，我希望构建过程有清晰的日志输出和错误提示，以便在构建失败时能快速定位问题。

#### 验收标准

1. THE Build_Script SHALL 在每个主要构建阶段（编译真机切片、编译模拟器切片、合并通用二进制、打包 XCFramework）开始时输出阶段描述信息
2. WHEN 构建成功完成时，THE Build_Script SHALL 输出 XCFramework 的最终路径
3. IF CMake 配置或编译过程失败，THEN THE Build_Script SHALL 立即终止并输出失败阶段的描述信息
4. THE Build_Script SHALL 在构建开始前清理之前的构建产物，避免残留文件影响新构建

### 需求 7：构建环境检查

**用户故事：** 作为 iOS 开发者，我希望脚本在构建前检查必要的工具是否存在，以便在缺少依赖时获得明确的错误提示。

#### 验收标准

1. THE Build_Script SHALL 在构建开始前检查 `cmake` 命令是否可用
2. THE Build_Script SHALL 在构建开始前检查 `xcodebuild` 命令是否可用
3. IF `cmake` 或 `xcodebuild` 不可用，THEN THE Build_Script SHALL 输出缺少工具的错误信息并以非零退出码终止
