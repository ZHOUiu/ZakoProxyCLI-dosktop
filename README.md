# ZakoAI Proxy · Windows 10/11 与 Android 打包仓

上游：[mizaawa/ZakoProxyCLI](https://github.com/mizaawa/ZakoProxyCLI)
本仓基线：**v0.16.3**（上游 0.16.3 原样 + 打包层，不做三方合并）

## 成品（`release/`）

| 文件 | 说明 | 大小 |
| --- | --- | --- |
| `ZakoAI-Proxy-0.16.3-Windows-x64.exe` | Windows 单文件版，双击即用（自动展开 DLL 与控制台资源） | 6.23 MB |
| `ZakoAI-Proxy-0.16.3-Windows-x64.zip` | Windows 目录版，解压后跑 `start.bat` 或 `ZakoAI.Desktop.exe` | 11.83 MB |
| `ZakoAIProxy-0.16.3-android.apk` | Android 安装包，包名 `io.zakoai.proxy`，minSdk 26 / targetSdk 35，三 ABI | 37.56 MB |
| `SHA256SUMS.txt` | 三个产物的校验值 | — |

SHA256：

```
4bafb69dd33b7642a4aa6bcd4d117bbbd9d957f358ba25ac6386824df2ca386f  ZakoAI-Proxy-0.16.3-Windows-x64.exe
5737f98bbb4e8e13fc844053285e4e630a3718f9c26d172d8711d0933c8f4589  ZakoAI-Proxy-0.16.3-Windows-x64.zip
1630c882be30144c5f1dc4d55255bbbc65c95a8eed005c0fcb3cb26b69bcbf1e  ZakoAIProxy-0.16.3-android.apk
```

## 仓库结构

```
src/                      上游 0.16.3 源码（Rust / 前端）+ 打包层 5 改 2 新
android/                  Android 工程（AGP 8.7.3 / Gradle 8.9 / JDK 21，含三 ABI jniLibs）
windows/                  Windows 启动器源码 ZakoAI.Desktop.cs
scripts/                  打包脚本 pack-win.ps1
build/                    0.16.3 新增构建辅助：build-android.cmd / build-apk.cmd / link-wrap.exe + 源码
docs/                     两个平台的 README
assets/                   图标（ico / png）
release/                  三个成品与校验值
_patches/local-layer.diff 打包层改动补丁（509 行）
改动总览.md               本轮打包记录：改动对照、构建链、踩坑、实测表
```

## 与上游的差异

本版对上游只做「打包层」，**不碰业务逻辑**：5 个改动文件 + 2 个新增文件。

| 文件 | 作用 |
| --- | --- |
| `src/src/launcher.rs`（新） | 导出 `zako_launch`，给 .NET 启动器 `LoadLibrary` + `GetProcAddress` 在自身进程内起服务（64 MB 栈线程） |
| `src/src/embedded.rs`（新） | JNI 宿主 `Java_io_zakoai_proxy_ProxyProcess_nativeServe`，给 Android 进程内跑 |
| `src/Cargo.toml` | `[lib] crate-type = ["rlib","cdylib"]` + android `jni` 依赖 |
| `src/src/main.rs` | 便携目录解析、文件日志、默认 `127.0.0.1:1990` |
| `src/src/update.rs` | 更新源换到本仓 + release 页白名单（上游两个仓容错保留） |
| `src/src/lib.rs` | 挂上 `launcher` / `embedded` 模块 |
| `src/web/src/App.tsx` | 控制台侧栏 GitHub 入口指向本仓 |

补丁留痕见 `_patches/local-layer.diff`（509 行）。

### 0.16.x 相对 0.14.7 的功能变化（与打包相关部分）

- **0.16.0**：按密钥管理自定义提示词与命名预设 —— `/api/keys/{id}/prompts`、`custom_instruction_enabled`、
  `custom_preset_count`，「编辑正文与预设」支持自定义文本、预设库预览/载入/另存/重命名/删除。
- **0.16.1**：自定义提示词界面跟随主题（纯前端调整）。
- **0.16.2**：新增 `deepseek-v4.1-flash-1214`、`minimax-m4-highspeed` 两个固定策略；固定策略 57 个、
  冷咖啡模板 16 个、冷咖啡精确预设 15 个。
- **0.16.3**：撤销 0.16.2 对 DeepSeek / MiniMax 的本地简写替换，恢复两者上游策略正文；
  其余模板、126 个上游来源文件与 42 份历史迁移快照不变。
- 更早的 0.14.8–0.15.0：冷咖啡上游同步、`zakoapi.ai` 域名迁移、Sub2API / New API 服务商面板与网关适配等。

## 从源码重建

> 交付/工作目录若含中文，`ld.lld` 与 NDK clang 会因路径编码失败。
> 0.16.3 这版用 cmd + 8.3 短路径（`D:\ZCODEW~1\...`）作为工作目录，并用 `build\link-wrap.exe`
> 把 cargo 写进响应文件的含中文长路径改写为短路径。

```powershell
# 0) 前端
cd <工作区>\src\web; npm ci; npm run build              # → src/web/dist

# 1) Windows 服务端 + 成品（启动器 + 目录 zip + 单文件 exe）
cd ..; cargo build --release                            # → target/release/{zakoai-proxy.exe, zakoai_proxy.dll}
powershell -File ..\scripts\pack-win.ps1

# 2) Android 原生库（三 ABI；NDK 复制到 <工作区>\ndkroot\android-ndk-r27c）
cmd /c <工作区>\build\build-android.cmd                  # → android\app\src\main\jniLibs\<abi>\libzakoai.so

# 3) APK
cmd /c <工作区>\build\build-apk.cmd                      # → android\app\build\outputs\apk\release\app-release.apk
```

`build\build-android.cmd` 逐 ABI 设置 `CC_<triple>` / `AR_<triple>` / `CARGO_TARGET_<TRIPLE>_LINKER` /
`RUSTFLAGS=-C linker=<工作区>\build\link-wrap.exe` 并调用 cargo；`build\link_wrap.cs` 是 `link-wrap.exe`
的源码（需要按本机路径改 `LongRoot` / `ShortRoot` / `Clang` / `ResourceDir` 四个常量后重新用 csc 编译）。
`build\build-apk.cmd` 设置 `JAVA_HOME` / `ANDROID_HOME` / `GRADLE_USER_HOME` / `ZAKO_WEB_DIST` 后运行
`gradle assembleRelease --no-daemon`。

关键点：`launcher.rs` 导出 `zako_launch`，启动器 `LoadLibrary("zakoai_proxy.dll")` 后在自身进程内起服务；
Android 10+ 禁止 exec 应用私有目录的可执行文件，所以 APK 走 JNI 宿主。

## 验证记录（0.16.3）

| 项目 | 方式 | 结果 |
| --- | --- | --- |
| 前端 | `npm run build`（含 `tsc --noEmit`） | 通过，dist 完整（含 `.gz` 预压缩） |
| Windows 编译 | `cargo build --release` | 通过，`zakoai-proxy.exe` 15,092,736 / `zakoai_proxy.dll` 14,637,568 |
| 单元测试 | `cargo test --lib --release` | 93 passed / 0 failed |
| 目录版 | 解压 zip → `ZakoAI.Desktop.exe` | 日志"已在进程内加载 zakoai_proxy.dll"；`/health` 200 `{"status":"ok","version":"0.16.3"}`；`/api/bootstrap` 200 |
| 单文件版 | 干净目录双击 | 展开 46 文件 + `.payload`（`0.16.3:6493019`）；`/health` 200，`<title>ZAKO · API Relay</title>` |
| Android 原生库 | `build-android.cmd` | 三 ABI 全过：arm64-v8a 13,299,864 / armeabi-v7a 10,325,800 / x86_64 14,307,352，均含 JNI 与 `zako_launch` 符号 |
| APK | `aapt2 dump badging` | `io.zakoai.proxy`，versionCode 1603，versionName 0.16.3，minSdk 26 / targetSdk 35 |
| APK 内容 | zip 列表 | 83 条目；三 ABI `libzakoai.so` + `assets/web/` 31 项（`.gz` 0 项） |
| APK 签名 | `apksigner verify --print-certs` | `CN=Android Debug`（本地调试签名） |
| 载荷自检 | `pack-win.ps1` 第 6 步 | trailer ok、payload 6,493,019 字节、偏移 = 启动器长度 35,840、`PK` 魔数正确 |

> 本轮无可用模拟器/实机（`adb devices` 为空），APK 只做静态校验，未上机跑。
> 同一套 JNI 宿主逻辑在 0.13.3 / 0.14.2 / 0.14.7 版于 Android 11 x86_64 验证过。

## 更新检查

「检查更新」与侧栏 GitHub 入口都指向 `ZHOUiu/ZakoProxyCLI-dosktop`：

- `src/src/update.rs`：`REPOSITORY` / `RELEASE_API` / `canonical_url` 三处已换；
- `parse_release` 白名单 = 本仓 canonical + 上游 `mizaawa/ZakoProxyCLI` + 上游旧 `zakoai-proxy-cli`（容错保留）；
- `IMAGE` 仍是 `ghcr.io/mizaawa/zakoai-proxy-cli:latest`，桌面/Android 包不涉及 Docker 路径。

要让「检查更新」查到东西，本仓需发布 release：tag 形如 `v0.16.3`、非 draft / 非 prerelease。
