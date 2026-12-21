# ZakoAI Proxy 0.16.3 · Android

APK：`ZakoAIProxy-0.16.3-android.apk`（本地调试签名，可直接安装）

- 包名 `io.zakoai.proxy`，版本 0.16.3（versionCode 1603），minSdk 26（Android 8.0），targetSdk 35
- ABI：`arm64-v8a` / `armeabi-v7a` / `x86_64`
- 权限：网络、前台服务、通知（后台保活）
- 控制台资源随 APK 内置，离线可用

## 安装与使用

1. 允许「安装未知来源应用」，安装 APK。
2. 打开 ZakoAI Proxy：首页显示运行状态、监听端口、数据目录与最近日志。
3. 服务监听 `127.0.0.1:1990`；就绪后可以：
   - 「浏览器打开控制台」→ 交给系统浏览器；
   - 「应用内打开」→ APK 内置 WebView 直接进控制台。
4. 控制台首次访问需创建管理员（密码 ≥ 12 位），然后按「分组 → 账号 → 密钥」配置。
5. 「密钥」编辑页按 0.16.x 的交互配置：搜索并勾选需要开启的模型即可保存，
   名称下方小字显示该模型实际使用的策略来源；展开「编辑正文与预设」还可按密钥
   启用自定义提示词并管理命名预设。
6. 前台通知常驻避免后台被冻结；「后台运行设置」可跳转电池优化白名单。

## 说明

- 服务端是 Rust 编译的 `libzakoai.so`，随 APK 的 `lib/<abi>/` 打包，通过 JNI 在 App 进程内的
  独立线程运行（Android 10+ 禁止 exec 应用私有目录里的可执行文件，所以不能像桌面那样跑 exe）。
- 数据保存在 App 私有目录 `files/data`，卸载即清除；控制台资源解包到 `files/web`，按版本戳
  （`.web-v0.16.3-r1`）判断是否需要重新展开。
- 覆盖安装请使用同一签名（本包为本地调试签名）。
- 「检查更新」指向 <https://github.com/ZHOUiu/ZakoProxyCLI-dosktop> 的 releases。

## 从源码重建

```powershell
# 1) 三 ABI 交叉编译（Windows 主机）
#    路径必须全程 ASCII：NDK clang 与 ld.lld 都打不开含中日韩字符的路径。
$env:ANDROID_NDK_HOME = 'D:\zkbuild\v0140\ndkroot\android-ndk-r27c'   # ASCII（可用 junction）
$env:ANDROID_API      = '28'
$env:JNILIBS_OUT      = '<ASCII 工作区>\android\app\src\main\jniLibs'
$env:TMP = $env:TEMP = $env:TMPDIR = '<ASCII 工作区>\tmp'             # clang 需要可写临时目录
cd <ASCII 工作区>\src; powershell -File .\build-android.ps1

# 2) 打 APK
cd <ASCII 工作区>\android
$env:ANDROID_HOME     = 'D:\zkbuild\v0140\sdkroot'
$env:ANDROID_SDK_ROOT = 'D:\zkbuild\v0140\sdkroot'
$env:GRADLE_USER_HOME = 'D:\zkbuild\v0140\gradlehome'
$env:ZAKO_WEB_DIST    = '<ASCII 工作区>\src\web\dist'
D:\zkbuild\v0140\gradleroot\gradle-8.9\bin\gradle.bat assembleRelease
# 产物 app\build\outputs\apk\release\app-release.apk
```

> 若工作区路径含非 ASCII 字符，可用该目录的 8.3 短路径（如 `D:\ZCODEW~1\DDSHWO~1\...`）作为
> ASCII 等价路径再编译。`ld.lld` 在链接期会把非 ASCII 路径按本地代码页传参，
> 结果是 `cannot open ...libxxx.rlib` —— 那不是依赖缺失，是路径编码问题。
>
> 0.16.3 这一版的构建还带了两处工具脚本（在工作树 `build\` 下，不随安装包分发）：
> `build-android.cmd` 用 `cmd` 的短路径工作目录逐 ABI 调用 cargo（PowerShell 会把短路径
> 还原成长路径），`link-wrap.exe` 在调 NDK clang 前把 rustc 响应文件里的长路径改写为短路径，
> 并显式传 ASCII 的 `-resource-dir`（否则 clang 写出的 ld.lld 响应文件会拆坏带空格的资源路径，
> 表现为 `ld.lld: error: unable to find library -lunwind`）。APK 由 `build\build-apk.cmd`
> 驱动 Gradle `assembleRelease` 生成。
