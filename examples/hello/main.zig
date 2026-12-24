//! The least a zui app needs on Android: a state, a view, and the activity that shows it.

const zui = @import("zui");
const roid = @import("zui_roid");

const State = struct { count: u32 = 0 };

var state: State = .{};

comptime {
    roid.exportActivity(State, &state, .{ .view = view });
}

fn view(ui: *zui.Ui, s: *State) void {
    // The status bar and the gesture bar are drawn over the window.
    const insets = roid.host().insets;
    ui.column(.{ .pad = 16 + @max(insets.top, insets.bottom), .gap = 10 });
    defer ui.end();

    ui.heading("Hello, Android");
    ui.label("Count: {d}", .{s.count});
    if (ui.button("Add one", .{ .kind = .primary })) s.count += 1;
}
