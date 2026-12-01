# ZakoAI Proxy · Windows 10/11 与 Android 打包仓

上游：[mizaawa/ZakoProxyCLI](https://github.com/mizaawa/ZakoProxyCLI)
本仓基线：**v0.14.7**（上游 0.14.7 原样 + 打包层，不再做三方合并）

## 成品（`release/`）

| 文件 | 说明 | 大小 |
| --- | --- | --- |
| `ZakoAI-Proxy-0.14.7-Windows-x64.exe` | Windows 单文件版，双击即用（自动展开 DLL 与控制台资源） | 6.23 MB |
| `ZakoAI-Proxy-0.14.7-Windows-x64.zip` | Windows 目录版，解压后跑 `start.bat` 或 `ZakoAI.Desktop.exe` | 11.82 MB |
| `ZakoAIProxy-0.14.7-android.apk` | Android 安装包，包名 `io.zakoai.proxy`，minSdk 26 / targetSdk 35，三 ABI | 36.79 MB |
| `SHA256SUMS.txt` | 三个产物的校验值 | — |

SHA256：

```
d0093db96548f5684e713146aa8c64d1eb0ed8a345b54e51807bf017b9021afe  ZakoAI-Proxy-0.14.7-Windows-x64.exe
e3c5ab6d55d8ea4a6e56c7b48a2fccd91c2c4aa61d4400ae865bbdfea1076b9d  ZakoAI-Proxy-0.14.7-Windows-x64.zip
685cdd6d38976953f2cf1b3a4bda6225a6c40b5f3df48842e0bf2980d61b40d4  ZakoAIProxy-0.14.7-android.apk
```

## 仓库结构

```
src/                      上游 0.14.7 源码（Rust / 前端）+ 打包层 5 改 2 新
android/                  Android 工程（AGP 8.7.3 / Gradle 8.9 / JDK 21，含三 ABI jniLibs）
windows/                  Windows 启动器源码 ZakoAI.Desktop.cs
scripts/                  打包脚本 pack-win.ps1
docs/                     两个平台的 README
assets/                   图标（ico / png）
release/                  三个成品与校验值
_patches/local-layer.diff 打包层改动补丁（194 行）
改动总览.md               本轮打包记录：改动对照、构建链、踩坑、实测表
```

## 与上游的差异

本版对上游只做「打包层」，**不碰业务逻辑**：5 个改动文件 + 2 个新增文件。

| 文件 | 作用 |
| --- | --- |
| `src/src/launcher.rs`（新） | 导出 `zako_launch`，给 .NET 启动器 `LoadLibrary` + `GetProcAddress` 在自身进程内起服务（64 MB 栈线程） |
| `src/src/embedded.rs`（新） | JNI 宿主 `Java_io_zakoai_proxy_ProxyProcess_nativeServe`，给 Android 进程内跑 |
| `src/Cargo.toml` | `[lib] crate-type = ["rlib","cdylib"]` + android `jni` 依赖 |
| `src/src/main.rs` | 便携目录解析、文件日志、默认 `127.0.0.1:1990`，并补 0.14.7 的余额刷新任务 |
| `src/src/update.rs` | 更新源换到本仓 + release 页白名单（上游两个仓容错保留） |
| `src/src/lib.rs` | 挂上 `launcher` / `embedded` 模块与后台任务 |
| `src/web/` | 控制台侧栏 GitHub 入口指向本仓 |

补丁留痕见 `_patches/local-layer.diff`（194 行）。

### 0.14.7 相对 0.14.2 的功能变化（与打包相关部分）

- **key 编辑器交互重写**：删掉「添加冷咖啡策略模板」展开区、模板下拉、应用按钮；改为搜索 + 勾选实际模型，
  新增 `/api/strategy-models` 与 `strategy_models` 保存字段；未知家族且无既有绑定的模型不可勾选，后端也拒绝保存。
- **多模型策略拆成单模型绑定**，取消一个名称不影响另一个；旧固定 ID、旧冷咖啡绑定、旧 `profile_ids` API 继续可用。
- **新增 provider 账号体系**：`src/provider_keys.rs`、`src/providers/balances.rs`、`/api/providers/{id}/keys`、
  `/api/accounts/{id}/provider-binding`、余额刷新任务；前端新增 `Providers.tsx` 改造与 `ProviderAccountImport`。
- **Playground**：`/api/playground*` 四个端点（模型列表、附件、搜索、对话）。
- **控制台静态服务**：`ServeFile` + `precompressed_gzip`，只对 `/assets/` 与 `/favicon.svg` 放行免鉴权，
  按指纹决定 `cache-control`；缺 `index.html` 时返回 503 文本提示。
- 目录规模：上游 `all()` = 44 条。

> 上一版的自建 `src/presets.rs` + `/api/presets` + `web/src/PresetPicker.tsx` + `profiles/zako-break/*`
> 已被上游新交互取代，本版**丢弃**，避免正文漂移。详见 `改动总览.md` 第 1 节对照表。

## 从源码重建

```powershell
# 0) 非 ASCII 交付目录先映射成 ASCII 路径（ld.lld / NDK clang 不吃中文路径）
New-Item -ItemType Junction -Path D:\zkv147 -Target '<repo>\v0147'

# 1) 前端
cd D:\zkv147\src\web; npm ci; npm run build          # → src/web/dist

# 2) Windows 服务端
cd ..; cargo build --release                         # → target/release/{zakoai-proxy.exe, zakoai_proxy.dll}

# 3) Windows 成品（编译启动器 + 目录 zip + 单文件 exe，自带载荷校验）
powershell -File D:\zkv147\scripts\pack-win.ps1

# 4) Android 原生库（NDK 路径必须纯 ASCII，TMP 必须可写）
$env:TMP = $env:TEMP = $env:TMPDIR = '<ASCII 工作区>\tmp'
$env:ANDROID_NDK_HOME = '<ndk>\android-ndk-r27c'
$env:ANDROID_API = '28'
$env:JNILIBS_OUT = '<ASCII 工作区>\android\app\src\main\jniLibs'
powershell -File .\src\build-android.ps1

# 5) APK
$env:ANDROID_HOME = '<sdk>'; $env:GRADLE_USER_HOME = '<gradle home>'
$env:ZAKO_WEB_DIST = '<ASCII 工作区>\src\web\dist'
cd <ASCII 工作区>\android; gradle assembleRelease --no-daemon
```

关键点：`launcher.rs` 导出 `zako_launch`，启动器 `LoadLibrary("zakoai_proxy.dll")` 后在自身进程内起服务；
Android 10+ 禁止 exec 应用私有目录的可执行文件，所以 APK 走 JNI 宿主。

## 验证记录（0.14.7）

| 项目 | 方式 | 结果 |
| --- | --- | --- |
| 前端 | `npm run build`（含 `tsc --noEmit`） | 通过，2447 模块，dist 41 文件 |
| Windows | `cargo build --release` | 通过，`zakoai-proxy.exe` 14,547,456 / `zakoai_proxy.dll` 14,224,896 |
| 目录版 | socket 探 `127.0.0.1:1990` | `200 {"status":"ok","version":"0.14.7"}` |
| 单文件版 | 干净目录双击 | 展开 43 文件 + `web\` + `zakoai_proxy.dll` + `.payload` |
| 单文件服务 | `/health`、`/`、`/assets/index-*.js` | 全 200，`<title>ZAKO · API Relay</title>` |
| APK | `aapt2 dump badging` | `io.zakoai.proxy`，versionCode 1407，minSdk 26 / targetSdk 35，三 ABI |
| APK 签名 | `apksigner verify --print-certs` | `CN=Android Debug`（本地调试签名） |
| 载荷自检 | `pack-win.ps1` 第 6 步 | trailer ok、payload 6,500,097 字节、偏移 = 启动器长度 35,328、`PK` 魔数正确 |

> 本轮无可用模拟器/实机（`adb devices` 为空），APK 只做静态校验，未上机跑。
> 同一套 JNI 宿主逻辑在 0.13.3 / 0.14.2 版于 Android 11 x86_64 验证过。

## 更新检查

「检查更新」与侧栏 GitHub 入口都指向 `ZHOUiu/ZakoProxyCLI-dosktop`：

- `src/src/update.rs`：`REPOSITORY` / `RELEASE_API` / `canonical_url` 三处已换；
- `parse_release` 白名单 = 本仓 canonical + 上游 `mizaawa/ZakoProxyCLI` + 上游旧 `zakoai-proxy-cli`（容错保留）；
- `IMAGE` 仍是 `ghcr.io/mizaawa/zakoai-proxy-cli:latest`，桌面/Android 包不涉及 Docker 路径。

要让「检查更新」查到东西，本仓需发布 release：tag 形如 `v0.14.7`、非 draft / 非 prerelease。