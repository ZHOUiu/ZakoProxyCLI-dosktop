@echo off
rem Cross-compiles zakoai-proxy as libzakoai.so for three Android ABIs.
rem Runs from the 8.3 short path of the work tree so cargo / NDK lld only ever
rem see ASCII paths (cmd preserves the short spelling as the working directory).
setlocal
set "ROOT=D:\ZCODEW~1\DDSHWO~1\v0163"
set "TMP=%ROOT%\tmp"
set "TEMP=%TMP%"
set "TMPDIR=%TMP%"
set "ANDROID_API=28"
set "CARGO_TARGET_DIR=%ROOT%\src\target\android"
set "TC=%ROOT%\ndkroot\android-ndk-r27c\toolchains\llvm\prebuilt\windows-x86_64\bin"
set "OUT=%ROOT%\android\app\src\main\jniLibs"
set "ZAKO_LINK_VERBOSE=1"
cd /d "%ROOT%\src" || exit /b 1

echo === aarch64-linux-android -^> arm64-v8a
set "ZAKO_LINK_TARGET=aarch64-linux-android28"
set "CCLINKER=%TC%\aarch64-linux-android28-clang.cmd"
set "LINKER=%ROOT%\build\link-wrap.exe"
set "CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER=%LINKER%"
set "CC_aarch64-linux-android=%CCLINKER%"
set "AR_aarch64-linux-android=%TC%\llvm-ar.exe"
set "RUSTFLAGS=-C linker=%LINKER%"
cargo build --release --locked --target aarch64-linux-android --lib || exit /b 1
if not exist "%ROOT%\src\target\android\aarch64-linux-android\release\libzakoai_proxy.so" exit /b 1
if not exist "%OUT%\arm64-v8a" mkdir "%OUT%\arm64-v8a"
copy /y "%ROOT%\src\target\android\aarch64-linux-android\release\libzakoai_proxy.so" "%OUT%\arm64-v8a\libzakoai.so" >nul || exit /b 1

echo === armv7-linux-androideabi -^> armeabi-v7a
set "ZAKO_LINK_TARGET=armv7a-linux-androideabi28"
set "CCLINKER=%TC%\armv7a-linux-androideabi28-clang.cmd"
set "LINKER=%ROOT%\build\link-wrap.exe"
set "CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER=%LINKER%"
set "CC_armv7-linux-androideabi=%CCLINKER%"
set "AR_armv7-linux-androideabi=%TC%\llvm-ar.exe"
set "RUSTFLAGS=-C linker=%LINKER%"
cargo build --release --locked --target armv7-linux-androideabi --lib || exit /b 1
if not exist "%ROOT%\src\target\android\armv7-linux-androideabi\release\libzakoai_proxy.so" exit /b 1
if not exist "%OUT%\armeabi-v7a" mkdir "%OUT%\armeabi-v7a"
copy /y "%ROOT%\src\target\android\armv7-linux-androideabi\release\libzakoai_proxy.so" "%OUT%\armeabi-v7a\libzakoai.so" >nul || exit /b 1

echo === x86_64-linux-android -^> x86_64
set "ZAKO_LINK_TARGET=x86_64-linux-android28"
set "CCLINKER=%TC%\x86_64-linux-android28-clang.cmd"
set "LINKER=%ROOT%\build\link-wrap.exe"
set "CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=%LINKER%"
set "CC_x86_64-linux-android=%CCLINKER%"
set "AR_x86_64-linux-android=%TC%\llvm-ar.exe"
set "RUSTFLAGS=-C linker=%LINKER%"
cargo build --release --locked --target x86_64-linux-android --lib || exit /b 1
if not exist "%ROOT%\src\target\android\x86_64-linux-android\release\libzakoai_proxy.so" exit /b 1
if not exist "%OUT%\x86_64" mkdir "%OUT%\x86_64"
copy /y "%ROOT%\src\target\android\x86_64-linux-android\release\libzakoai_proxy.so" "%OUT%\x86_64\libzakoai.so" >nul || exit /b 1

echo ALL-ABIS-DONE
exit /b 0
