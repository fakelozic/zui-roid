#!/usr/bin/env bash
# zui-roid's tests on an Android phone, over adb: the test binary is built for 64-bit ARM Android against
# the NDK's Bionic, pushed to /data/local/tmp/zui-roid-test and run there as the adb shell user. Nothing is
# installed; the folder is removed afterwards. It doesn't start an activity: for that, run an app. zui has a
# script of its own like this for the layers below.
#
# Usage: scripts/android-tests.sh          (OPTIMIZE=ReleaseSafe for a release build)
#        ZUI=../zui scripts/android-tests.sh      with a checkout of zui
# Needs: adb with one phone attached, and the NDK in $ANDROID_HOME (or ~/Android/Sdk). The NDK version is
# the newest installed, or $ANDROID_NDK_VERSION.
set -euo pipefail
cd "$(dirname "$0")/.."

fork=()
[ -z "${ZUI:-}" ] || fork=("--fork=$(realpath "$ZUI")")
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
ndk=${ANDROID_NDK_VERSION:-$(ls "$sdk/ndk" 2>/dev/null | sort -V | tail -n 1 || true)}
[ -n "$ndk" ] || { echo "No NDK in $sdk/ndk" >&2; exit 1; }
api=31
sysroot=$sdk/ndk/$ndk/toolchains/llvm/prebuilt/linux-x86_64/sysroot
libs=$sysroot/usr/lib/aarch64-linux-android/$api
[ -d "$libs" ] || { echo "No Bionic for API $api in $sysroot" >&2; exit 1; }

# Zig brings no Bionic: a libc paths file points it at the NDK's headers and stubs.
mkdir -p .zig-cache/android
libc=.zig-cache/android/libc.txt
cat > "$libc" <<EOF
include_dir=$sysroot/usr/include
sys_include_dir=$sysroot/usr/include/aarch64-linux-android
cc_dir=$libs
crt_dir=$libs
msvc_lib_dir=
kernel32_lib_dir=
darwin_sdk_dir=
EOF

optimize=${OPTIMIZE:-Debug}
echo "== building for aarch64-linux-android.$api (NDK $ndk), $optimize"
zig build device-tests -Dtarget=aarch64-linux-android.$api -Doptimize="$optimize" -Dlibc-file="$PWD/$libc" \
    --prefix .zig-cache/android/out "${fork[@]}"
bin=.zig-cache/android/out/test/test-roid
[ -x "$bin" ] || { echo "no test binary" >&2; exit 1; }

[ "$(adb get-state 2>/dev/null)" = device ] || { echo "No phone on adb" >&2; exit 1; }
dir=/data/local/tmp/zui-roid-test
trap 'adb shell "rm -rf $dir" >/dev/null 2>&1 || true' EXIT
adb shell "rm -rf $dir && mkdir -p $dir"
adb push -q "$bin" "$dir/"
out=$(adb shell "cd $dir && ./test-roid 2>&1; echo \"exit=\$?\"")
status=$(grep -o 'exit=[0-9]*' <<<"$out" | tail -n 1 || true)
if [ "$status" != exit=0 ]; then
    tail -n 30 <<<"$out" | sed 's/^/   | /'
    echo "failed on the phone (${status:-no answer})"
    exit 1
fi
echo "$(grep -E '^[0-9]+ passed|^All [0-9]+ tests passed' <<<"$out" | tail -n 1): passed on the phone"
