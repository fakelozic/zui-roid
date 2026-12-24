//! The whole build of a zui app's Android library: zig-out/lib/libhello.so, and the Kotlin that goes
//! into the APK with it, in zig-out/kotlin/.
//!
//!   zig build -Dsysroot=$ANDROID_HOME/ndk/VERSION/toolchains/llvm/prebuilt/linux-x86_64/sysroot

const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const sysroot = b.option([]const u8, "sysroot", "The NDK's sysroot") orelse @panic("give -Dsysroot=, the NDK's sysroot");
    const arch = "aarch64-linux-android";
    const target = b.resolveTargetQuery(.{ .cpu_arch = .aarch64, .os_tag = .linux, .abi = .android, .android_api_level = 31 });
    const libs = b.fmt("{s}/usr/lib/{s}/31", .{ sysroot, arch });

    const roid = b.dependency("zui_roid", .{ .target = target, .optimize = optimize });
    const module = b.createModule(.{
        .root_source_file = b.path("main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{ .name = "zui", .module = roid.module("zui") },
            .{ .name = "zui_roid", .module = roid.module("zui_roid") },
        },
    });
    module.addLibraryPath(.{ .cwd_relative = libs });
    for (@import("zui_roid").libs) |name| module.linkSystemLibrary(name, .{});

    const lib = b.addLibrary(.{ .name = "hello", .linkage = .dynamic, .root_module = module });
    // Zig brings no Bionic, Android's C library: this says where the NDK has it.
    lib.setLibCFile(b.addWriteFiles().add("libc.txt", b.fmt(
        \\include_dir={0s}/usr/include
        \\sys_include_dir={0s}/usr/include/{1s}
        \\cc_dir={2s}
        \\crt_dir={2s}
        \\msvc_lib_dir=
        \\kernel32_lib_dir=
        \\darwin_sdk_dir=
        \\
    , .{ sysroot, arch, libs })));
    // Loadable on phones with 16 KB memory pages too.
    lib.link_z_max_page_size = 16384;
    b.installArtifact(lib);
    b.installDirectory(.{ .source_dir = roid.path("kotlin"), .install_dir = .prefix, .install_subdir = "kotlin" });
}
