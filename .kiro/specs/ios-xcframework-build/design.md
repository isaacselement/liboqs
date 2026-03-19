# 设计文档

## 概述

本设计描述 `scripts/build-ios.sh` 构建脚本的实现方案，该脚本将 liboqs C 库编译为 iOS XCFramework 格式。脚本需要为三个目标平台分别编译静态库（iOS 真机 arm64、iOS 模拟器 arm64、iOS 模拟器 x86_64），然后使用 `lipo` 将两个模拟器架构合并为通用二进制，最终通过 `xcodebuild -create-xcframework` 打包为 `.xcframework`。

脚本设计参考了项目中已有的 `scripts/build-android.sh` 的风格和结构，并复用 `.CMake/apple.cmake` 工具链文件进行交叉编译。

## 架构

```mermaid
flowchart TD
    A[build-ios.sh 入口] --> B[解析命令行参数]
    B --> C[环境检查: cmake, xcodebuild]
    C --> D[清理旧构建产物]
    D --> E[编译 iOS 真机 arm64]
    E --> F[编译模拟器 arm64]
    F --> G[编译模拟器 x86_64]
    G --> H[lipo 合并模拟器切片]
    H --> I[复制头文件到各切片目录]
    I --> J[xcodebuild -create-xcframework]
    J --> K[输出最终路径]
```

构建流程是线性的，每个阶段依赖前一阶段的产物。脚本使用 `set -e` 确保任何步骤失败时立即终止。

### 设计决策

1. **使用 Makefile 生成器而非 Xcode 生成器**：`apple.cmake` 工具链支持多种 CMake 生成器，但对于命令行自动化构建，Unix Makefiles 更简单可靠，不需要 Xcode 项目文件。

2. **分别编译模拟器架构再 lipo 合并**：`apple.cmake` 的 `SIMULATORARM64` 和 `SIMULATOR64` 平台各自只支持单一架构。使用 `lipo` 合并是标准做法，也是 `apple.cmake` 文档中推荐的方式。

3. **默认 Deployment Target 为 13.0**：iOS 13 是一个合理的最低版本，覆盖了绝大多数活跃设备，同时 `apple.cmake` 默认值为 11.0，我们选择更高版本以匹配现代 iOS 开发实践。

4. **禁用 OpenSSL 和 DIST_BUILD**：iOS 平台不需要 OpenSSL（系统提供 CommonCrypto），禁用 `OQS_DIST_BUILD` 可以针对目标架构生成更优化的代码。

## 组件与接口

脚本是单文件 Shell 脚本（`scripts/build-ios.sh`），内部按功能划分为以下逻辑段：

### 1. 帮助信息函数 `show_help()`
- 输出使用说明，包括所有可选参数
- 被 `-h` / `--help` 参数触发

### 2. 参数解析段
- 使用 `getopts` 解析 `-b`（构建目录）、`-d`（deployment target）、`-o`（输出目录）、`-f`（额外 CMake 标志）、`-h`（帮助）
- 设置默认值：构建目录 `build-ios`、deployment target `13.0`、输出目录等于构建目录

### 3. 环境检查段
- 使用 `command -v` 检查 `cmake` 和 `xcodebuild` 是否可用
- 不可用时输出错误信息并 `exit 1`

### 4. CMake 编译函数 `build_slice()`
- 参数：平台名称（如 `OS64`、`SIMULATORARM64`、`SIMULATOR64`）、构建子目录名
- 执行 CMake 配置和构建
- 公共 CMake 参数：
  - `-DCMAKE_TOOLCHAIN_FILE=.CMake/apple.cmake`
  - `-DPLATFORM=<platform>`
  - `-DDEPLOYMENT_TARGET=<deployment_target>`
  - `-DOQS_USE_OPENSSL=OFF`
  - `-DOQS_BUILD_ONLY_LIB=ON`
  - `-DCMAKE_BUILD_TYPE=Release`
  - `-DOQS_DIST_BUILD=OFF`
  - 用户额外标志 `$EXTRAFLAGS`

### 5. lipo 合并段
- 将模拟器 arm64 和 x86_64 的 `liboqs.a` 合并为通用二进制

### 6. 头文件复制段
- 从构建目录中复制 `include/oqs/` 头文件到各切片的 `include` 目录

### 7. XCFramework 打包段
- 调用 `xcodebuild -create-xcframework`，传入真机切片和合并后的模拟器切片
- 每个切片通过 `-library <path> -headers <headers_path>` 指定

### 接口（命令行参数）

| 参数 | 说明 | 默认值 |
|------|------|--------|
| `-b <dir>` | 构建工作目录 | `build-ios` |
| `-d <version>` | 最低 iOS 部署版本 | `13.0` |
| `-o <dir>` | XCFramework 输出目录 | 等于构建目录 |
| `-f <flags>` | 额外 CMake 配置标志 | 无 |
| `-h` / `--help` | 显示帮助信息 | - |

## 数据模型

本功能为 Shell 脚本，不涉及持久化数据模型。关键的目录结构如下：

```
<build-dir>/
├── device-arm64/           # iOS 真机 arm64 构建目录
│   └── lib/liboqs.a
├── simulator-arm64/        # 模拟器 arm64 构建目录
│   └── lib/liboqs.a
├── simulator-x86_64/       # 模拟器 x86_64 构建目录
│   └── lib/liboqs.a
├── simulator-universal/    # lipo 合并后的模拟器通用二进制
│   ├── lib/liboqs.a
│   └── include/oqs/        # 头文件
├── device-arm64-headers/   # 真机切片头文件
│   └── include/oqs/
└── liboqs.xcframework      # 最终产物（或在 -o 指定的目录下）
```

CMake 构建产物路径：
- 静态库：`<slice-build-dir>/lib/liboqs.a`
- 头文件：`<slice-build-dir>/include/oqs/*.h`（包含生成的 `oqsconfig.h`）

