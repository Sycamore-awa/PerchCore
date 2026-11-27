# Flutter 原生库适配器

该 Flutter 插件只负责将 `perch-ffi` 打包进 App。它不包含 UI、MethodChannel 业务接口或渲染器。

## Android

Android Gradle 构建会用 NDK clang 将 `perch-ffi` 编译为 `libperch_ffi.so`，并放入 APK 的 `jniLibs`。当前只声明 `arm64-v8a`，需要：

- Rust stable 与 `aarch64-linux-android` target。
- Android SDK 36、NDK `28.2.13676358`。
- Linux x86_64 或 macOS 构建主机。

```sh
rustup target add aarch64-linux-android
flutter build apk --debug --target-platform android-arm64
```

Gradle 默认从本目录向上寻找四级 PerchCore 工作区。可用 `PERCH_CORE_DIR` 指定另一份源码，`CARGO_TARGET_DIR` 覆盖 Rust 产物目录，`PERCH_ANDROID_API` 覆盖默认 API 24。

在 PerchCore 根目录运行 `just android-symbols` 可做不依赖设备的主机侧检查：编译 arm64-v8a `.so`，并验证 ELF 架构、系统共享库依赖和三个 C ABI 导出。Gradle 每次都会调用构建脚本，增量编译由 Cargo 判定，避免 Rust 源码更新后误用旧 `.so`。

## iOS

使用方在自己的 Flutter App pubspec 中以路径依赖接入本目录，配合纯 Dart perch_core 绑定。需要 macOS、Xcode、Rust 和 CocoaPods；当前插件部署目标为 iOS 18。

build_rust.sh 默认从 integrations/flutter/perch_core_ffi/ios 向上寻找四级仓库根目录。可用 PERCH_CORE_DIR 指定另一份 Rust workspace；CARGO_TARGET_DIR 可覆盖构建产物目录。

它不提供独立 pub.dev 发布。Android 当前仅验证 arm64；iOS 新目录布局的 App 编译和真机行为仍需使用方验收。

许可证为 [MIT](../../../LICENSE)。
