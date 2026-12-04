const std = @import("std");

const Color = enum(u3) {
    r,
    o,
    y,
    g,
    b,
    v,
    wild,

    const Self = @This();

    fn parse(c: u8) !Color {
        return switch (c) {
            'r' => .r,
            'o' => .o,
            'y' => .y,
            'g' => .g,
            'b' => .b,
            'v' => .v,
            '?' => .wild,
            else => error.InvalidColor,
        };
    }
};

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var lines = std.mem.tokenizeAny(u8, input, " \t\r\n");
    var rows: std.ArrayList([]Color) = .empty;
    while (lines.next()) |line| {
        const colors = try init.gpa.alloc(Color, line.len);
        for (line, colors) |c, *color| {
            color.* = try Color.parse(c);
        }
        try rows.append(init.gpa, colors);
    }

    defer {
        for (rows.items) |row| {
            init.gpa.free(row);
        }
        rows.deinit(init.gpa);
    }

    std.debug.print("Part 1: {d}\n", .{try part1(init.gpa, rows)});
    std.debug.print("Part 2: {d}\n", .{try part2(init.gpa, rows)});
}

fn merge(source: []const Color, destination: []Color) bool {
    for (0..source.len) |i| {
        if (i >= destination.len) {
            return false;
        }

        if (source[i] == Color.wild) {
            continue;
        }

        if (destination[i] == Color.wild) {
            destination[i] = source[i];
            continue;
        }

        if (destination[i] != source[i]) {
            return false;
        }
    }

    return true;
}

fn patternExists(allocator: std.mem.Allocator, row: []const Color, width: usize) !bool {
    const pattern = try allocator.alloc(Color, width);
    defer allocator.free(pattern);
    @memset(pattern, .wild);

    var windows = std.mem.window(Color, row, width, width);
    while (windows.next()) |window| {
        if (!merge(window, pattern)) {
            return false;
        }
    }

    return true;
}

fn minPrintCost(allocator: std.mem.Allocator, row: []const Color) !usize {
    for (1..row.len) |width| {
        if (try patternExists(allocator, row, width)) {
            return width;
        }
    }

    return row.len;
}

fn part1(allocator: std.mem.Allocator, rows: std.ArrayList([]Color)) !usize {
    var sum: usize = 0;

    for (rows.items) |row| {
        const cost: usize = try minPrintCost(allocator, row);
        sum = sum + cost;
    }
    return sum;
}

fn part2(allocator: std.mem.Allocator, rows: std.ArrayList([]Color)) !usize {
    const flattened: []Color = try std.mem.concat(allocator, Color, rows.items);
    defer allocator.free(flattened);

    return try minPrintCost(allocator, flattened);
}
