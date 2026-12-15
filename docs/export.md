# 构建 Julius

项目使用 [Godot 4.8 stable 标准版及同版本导出模板](https://godotengine.org/download/archive/4.8-stable/)。脚本支持 macOS 和 Linux 上的 Bash，iOS 需要 macOS。默认调用 PATH 中的 `godot`，也可以将 `GODOT` 设为编辑器可执行文件的绝对路径。所有产物都在 Git 忽略的 `builds/` 里。

## 直接试玩及 PCK

在仓库根目录执行以下命令。第一条导入资源，第二条运行游戏。

```sh
godot --headless --import
godot --path .
```

共享给已安装 Godot 的朋友时，可以只传一个游戏数据包。使用同版本编辑器加载它。

```sh
./scripts/export.sh pck
godot --main-pack "$PWD/builds/Julius.pck"
```

## Android arm64

安装 JDK 17 和带有 platform-tools、build-tools 36.1.0、platforms/android-36 和 cmdline-tools/latest 的 Android SDK。可按 [Godot Android 指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) 配置。将模板安装到编辑器默认路径，或将 `GODOT_EXPORT_TEMPLATES` 设为包含 `4.8.stable/android_debug.apk` 的目录。以下是 macOS 示例。

```sh
export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
export ANDROID_HOME="$HOME/Library/Android/sdk"
./scripts/export.sh android
"$ANDROID_HOME/platform-tools/adb" install -r builds/Julius.apk
```

macOS 使用已安装的编辑器，请在 Godot 编辑器设置的 Android 页面指定 JDK 17 和 Android SDK 的实际目录。Linux 使用临时编辑器目录。脚本使用预编译 arm64 模板，最后调用 `apksigner verify` 验签。第一次本地构建会生成专用调试密钥 `~/.android/julius-debug.keystore`，后续构建可直接覆盖安装。也可提供 Godot 的 `GODOT_ANDROID_KEYSTORE_DEBUG_PATH`、`GODOT_ANDROID_KEYSTORE_DEBUG_USER` 和 `GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD`。请勿在 Git 中存储密钥、签名密码或正式发布证书。

GitHub Actions 在拉取请求上运行测试，推送至 main 或手动启动工作流还会生成 `Julius-arm64-debug`，保留 14 天。CI 每次使用临时调试密钥。跨构建的签名可能不同，Android 可能拒绝覆盖安装。卸载会清除本地进度。建议需要保留进度的玩家使用固定本地密钥构建。

Android 图标包含独立前景、纸色底层和单色轮廓。Godot 4.8 的非 Gradle 模板把带单色图的 XML 写入 `res/mipmap-anydpi-v26/icon.xml`。本地 `aapt2 dump badging` 提示另一个名为 `themed_icon.xml` 的引用路径为空，退出码为 0。通过 `aapt2 dump xmltree builds/Julius.apk --file res/mipmap-anydpi-v26/icon.xml` 可以逐项核对实际打包的三层图标。桌面验签无法验证各个手机启动器的显示效果。

## iOS 导出及未签名编译

安装完整 Xcode 和匹配的 Godot iOS 导出模板。第一条命令导出 Xcode 项目，第二条会重新导出并编译通用 iOS 设备的调试构建。两条任选其一。

```sh
./scripts/export.sh ios
IOS_BUILD=1 ./scripts/export.sh ios
```

打开 `builds/ios/Julius.xcodeproj`。脚本默认使用占位 Team ID `0000000000`，不会签名、上传或发布。可以在本机通过 `IOS_TEAM_ID` 环境变量传入自己的十位团队编号，替换只发生在临时项目副本中。重新导出前，旧工程会移动到 `builds/ios-previous.*/ios`。

发布前需要配置自己的 Bundle ID 和开发者团队，检查签名、隐私信息、图标与应用元数据，在真机上完成触控、性能及音频测试，再用正式配置归档并通过 App Store Connect 送审。相关步骤参见 [Godot iOS 指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)。

## iOS 验收范围

本项目使用通用 iOS 设备目标编译。实测官方 Godot 4.8 导出模板的模拟器库存在架构差异，libgodot 提供 x86_64，AccessKit 提供 arm64。当前模拟器构建链接失败，设备目标 arm64 编译不受此问题影响。
