#!/usr/bin/env bash
# zui-roid's check: run it before every commit. Each step runs even when an earlier one fails, and the
# script exits non-zero if any failed. Steps: formatting, the tests (at least as many as scripts/min-tests
# says) in Debug, ReleaseSafe and under ThreadSanitizer, the hello example from a fresh package, and the
# Kotlin.
#
# Usage: scripts/check.sh                 with the zui that build.zig.zon names
#        ZUI=../zui scripts/check.sh      with a checkout of zui in its place
# The last two steps need the NDK, and android.jar with a Kotlin compiler (KOTLIN_HOME, or mise's). A step
# whose tools aren't there is left out, and the last line says so.
# Build caches stay in the repo's .zig-cache and ~/.cache/zig; nothing is written to /tmp.
set -u
cd "$(dirname "$0")/.."
mkdir -p .zig-cache

fork=()
[ -z "${ZUI:-}" ] || fork=("--fork=$(realpath "$ZUI")")
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
failed=()
left_out=()
step() {
    local name=$1 status
    shift
    echo "== $name"
    "$@"
    status=$?
    case $status in
        0) echo "   ok" ;;
        77) left_out+=("$name") ;;
        *) echo "   FAILED: $name"; failed+=("$name") ;;
    esac
}

# A fresh id makes every test run again, so the summary has counts instead of "cached".
run_id="$(date +%s%N)"

# Runs the tests with the given build options; fewer than the minimum is a failure, since a file whose
# tests were cut off still "passes" with none.
tests() {
    local log=.zig-cache/check-tests.log min passed
    if ! zig build test --summary all "${fork[@]}" "-Dcheck-run=$run_id$*" "$@" >"$log" 2>&1; then
        tail -n 40 "$log" | sed 's/^/   | /'
        return 1
    fi
    passed=$(sed -n 's/^Build Summary.*; \([0-9]*\)\/[0-9]* tests passed.*/\1/p' "$log" | tail -n 1)
    min=$(head -n 1 scripts/min-tests | tr -d '[:space:]')
    echo "   ${passed:-no} tests passed (minimum ${min:-missing})"
    [[ $passed =~ ^[0-9]+$ && $min =~ ^[0-9]+$ ]] && [ "$passed" -ge "$min" ]
}

# The example, against a package as an app fetches it: Zig then leaves out what .paths doesn't name.
hello() {
    local ndk sysroot dir status
    ndk=${ANDROID_NDK_VERSION:-$(ls "$sdk/ndk" 2>/dev/null | sort -V | tail -n 1)}
    sysroot=$sdk/ndk/$ndk/toolchains/llvm/prebuilt/linux-x86_64/sysroot
    [ -n "$ndk" ] && [ -d "$sysroot" ] || { echo "   left out: no NDK in $sdk/ndk"; return 77; }
    dir=$(mktemp -d "$PWD/.zig-cache/hello.XXXXXXXX") || return 1
    (
        set -e
        tar -cf "$dir/zui-roid.tar" build.zig build.zig.zon src kotlin LICENSE README.md
        mkdir "$dir/hello"
        cp examples/hello/build.zig examples/hello/build.zig.zon examples/hello/main.zig "$dir/hello"
        cd "$dir/hello"
        # Left there, the line that names a folder would make Zig save the archive as a folder too.
        sed -i '/\.zui_roid = /d' build.zig.zon
        zig fetch --save=zui_roid ../zui-roid.tar
        zig build --summary line "${fork[@]}" "-Dsysroot=$sysroot"
        test -f zig-out/kotlin/io/github/fakelozic/zui/ZuiActivity.kt
        # What Android looks for: the way in, and the activity's native methods.
        for name in ANativeActivity_onCreate Java_io_github_fakelozic_zui_ZuiActivity_nativeBack; do
            grep -q "$name" zig-out/lib/libhello.so || { echo "libhello.so has no $name"; exit 1; }
        done
    ) 2>&1 | sed 's/^/   /'
    status=${PIPESTATUS[0]}
    rm -rf -- "${dir:?}"
    return "$status"
}

kotlin() {
    local home=${KOTLIN_HOME:-$(mise where kotlin 2>/dev/null)/kotlinc} jar out=.zig-cache/check-kotlin.jar
    jar=$(ls "$sdk"/platforms/android-*/android.jar 2>/dev/null | sort -V | tail -n 1)
    [ -x "$home/bin/kotlinc" ] && [ -n "$jar" ] || { echo "   left out: no kotlinc or no android.jar"; return 77; }
    "$home/bin/kotlinc" -jvm-target 17 -no-reflect -Werror -classpath "$jar" -d "$out" \
        $(find kotlin -name '*.kt') 2>&1 | grep -v '^WARNING:' | sed 's/^/   /'
    return "${PIPESTATUS[0]}"
}

step "zig fmt --check" zig fmt --check build.zig src examples
step "tests" tests
step "tests, ReleaseSafe" tests -Doptimize=ReleaseSafe
step "tests, ThreadSanitizer" tests -Dsanitize-thread=true
step "the hello example, from a fresh package" hello
step "the Kotlin compiles" kotlin

if [ ${#failed[@]} -ne 0 ]; then
    printf 'check failed:'; printf ' [%s]' "${failed[@]}"; echo
    exit 1
fi
if [ ${#left_out[@]} -ne 0 ]; then
    printf 'check passed, but left out:'; printf ' [%s]' "${left_out[@]}"; echo
    exit 0
fi
echo "check passed"
