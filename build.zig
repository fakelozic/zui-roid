//! zui-roid: zui apps on Android. An app depends on this package alone and takes three things from it:
//!
//!   const dep = b.dependency("zui_roid", .{ .target = ..., .optimize = ... });
//!   dep.module("zui_roid")   the activity: `exportActivity`, `host`
//!   dep.module("zui")        the zui it was built with, so that there is only ever one
//!   dep.path("kotlin")       the Java side, `ZuiActivity`, to compile into the APK
//!
//! and links `libs`. examples/hello/build.zig does all of it. `zig build test` runs what needs no phone.

const std = @import("std");

/// The system libraries an app links: activity, input, looper and choreographer; the window; the log.
/// In an app's build script: `@import("zui_roid").libs`.
pub const libs = [_][]const u8{ "android", "nativewindow", "log" };

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const zui = b.dependency("zui", .{ .target = target, .optimize = optimize }).module("zui");
    b.modules.put(b.allocator, "zui", zui) catch @panic("OOM");
    const roid = b.addModule("zui_roid", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        // Left unset, this module and zui's take the setting of the app that imports them.
        .sanitize_thread = b.option(bool, "sanitize-thread", "Build the tests with ThreadSanitizer, to look for races"),
        .imports = &.{.{ .name = "zui", .module = zui }},
    });

    const filters = b.option([]const []const u8, "test-filter", "Run only the tests whose names contain this") orelse &.{};
    const tests = b.addTest(.{ .name = "test-roid", .root_module = roid, .filters = filters });
    // The NDK's C library, which Zig doesn't bring, is only there to link with dynamically.
    if (b.option([]const u8, "libc-file", "A libc paths file for the test binary (zig libc), for Android")) |path|
        tests.setLibCFile(.{ .cwd_relative = path });
    if (target.result.abi.isAndroid()) tests.linkage = .dynamic;
    const run = b.addRunArtifact(tests);
    // A fresh value runs the tests again, so that a check counts them instead of reading "cached".
    if (b.option([]const u8, "check-run", "Any new value runs the tests again")) |id| run.setEnvironmentVariable("CHECK_RUN", id);
    b.step("test", "Run the tests that need no phone").dependOn(&run.step);
    b.step("device-tests", "Install the test binary in zig-out/test/, to run on a phone")
        .dependOn(&b.addInstallArtifact(tests, .{ .dest_dir = .{ .override = .{ .custom = "test" } } }).step);
}
