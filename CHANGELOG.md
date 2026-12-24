# Changelog

Every change an app might notice, newest first. Breaking changes say how to migrate.

## 0.1.0-dev (unreleased)

- The first version of its own: `zui.android` from zui 0.2.0-dev (92d24866a087), with nothing changed but its place.
- **Migration** from `zui.android`:
  1. In build.zig.zon, depend on `zui_roid`.
  2. In build.zig, take `module("zui")` and `module("zui_roid")` from it, for the app, its tests and its tools
     alike, and `path("kotlin")` where `zui_dep.path("src/android/kotlin")` was.
  3. In the code, `zui.android.X` is `@import("zui_roid").X`.

  The manifest, the JNI symbols and `ZuiActivity`'s name stay as they are.
