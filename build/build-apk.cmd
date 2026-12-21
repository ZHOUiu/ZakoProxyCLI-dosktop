@echo off
rem Builds the release APK with the offline Gradle 8.9 + JDK 21 + SDK 35 toolchain.
setlocal
set "ROOT=D:\ZCODEW~1\DDSHWO~1\v0163"
set "JAVA_HOME=D:\zkbuild\v0140\jdkroot\jdk-21.0.2"
set "ANDROID_HOME=D:\zkbuild\v0140\sdkroot"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
set "GRADLE_USER_HOME=D:\zkbuild\v0140\gradlehome"
set "ZAKO_WEB_DIST=%ROOT%\src\web\dist"
set "TMP=%ROOT%\tmp"
set "TEMP=%TMP%"
cd /d "%ROOT%\android" || exit /b 1
call "D:\zkbuild\v0140\gradleroot\gradle-8.9\bin\gradle.bat" assembleRelease --no-daemon || exit /b 1
echo APK-DONE
exit /b 0
