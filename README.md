# zui-roid

[zui](https://github.com/fakelozic/zui) apps on Android 12 and later. The view that `zui.run` shows in a Linux
window is drawn on the CPU into an Android window, with touch, insets, the back gesture, haptics and the
clipboard.

zui is for Linux first. What only Android needs is here, so that neither holds the other up. All widgets, text
and drawing are zui's; there is no second copy.

## An app

```zig
const zui = @import("zui");
const roid = @import("zui_roid");

const State = struct { count: u32 = 0 };
var state: State = .{};

comptime {
    roid.exportActivity(State, &state, .{ .view = view });
}

fn view(ui: *zui.Ui, s: *State) void { ... }
```

[examples/hello](examples/hello) is that app with its whole build. In short: depend on this package alone, and
take three things from it.

| From the package | What it is |
|---|---|
| `module("zui_roid")` | `exportActivity`, `host()`, `Insets`, `Haptic`, `log` |
| `module("zui")` | the zui it was built with. Another zui beside it has types of its own, which don't fit. |
| `path("kotlin")` | `ZuiActivity`, to compile into the APK. Always take it from the same version as the Zig. |

Link the libraries in `@import("zui_roid").libs`. In the manifest the activity is
`io.github.fakelozic.zui.ZuiActivity`, with the library's name in `android.app.lib_name`.

The [calculator](https://github.com/fakelozic/zroid-tools/tree/main/apps/calculator) in zroid-tools is a whole
app: its manifest, and a script that makes the APK without Gradle.

## What is in it

| Part | What it does |
|---|---|
| [`src/root.zig`](src/root.zig) | The library behind the activity: its thread, its frames, what the app can ask for |
| [`src/present.zig`](src/present.zig) | Getting a frame to the screen, along the way the panel lies |
| [`src/touch.zig`](src/touch.zig) | Fingers to pointer events |
| [`src/ndk.zig`](src/ndk.zig) | The Android functions used, declared by hand |
| [`kotlin/`](kotlin) | `ZuiActivity`, the little that only Java can do |

## Working on it

Use Zig 0.17.1.

| To | Run |
|---|---|
| Check everything, before a commit | `scripts/check.sh` |
| Check it with a zui you are changing | `ZUI=../zui scripts/check.sh` |
| Run the tests | `zig build test` |
| Run them on a phone, over adb | `scripts/android-tests.sh` |

The tests cover touches, the copy to the screen, turning and two activities at once. Starting, turning, locking
and coming back need a real app on a real phone.

To move to a newer zui: `zig fetch --save=zui "git+https://github.com/fakelozic/zui#COMMIT"`, the check, then an
app on a phone.

Until 24 December 2026 this was `zui.android`, in zui itself. The history from there is kept.

## License

[MIT](LICENSE)
