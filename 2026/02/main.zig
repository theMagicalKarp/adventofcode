const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    const colors = try init.gpa.alloc(Color, input.len);
    defer init.gpa.free(colors);
    for (input, colors) |c, *color| {
        color.* = try Color.parse(c);
    }

    std.debug.print("Part 1: {d}\n", .{try part1(colors)});
    std.debug.print("Part 2: {d}\n", .{try part2(init.gpa, colors)});
}

const Color = enum(u3) {
    o,
    y,
    g,
    b,
    v,
    // Having red be last is a little unintuitive, but it's important for
    // part 2, where we sort the values in descending order, and we should
    // prioritize red as the starting point.
    r,

    fn parse(c: u8) !Color {
        return switch (c) {
            'r' => .r,
            'o' => .o,
            'y' => .y,
            'g' => .g,
            'b' => .b,
            'v' => .v,
            else => error.InvalidColor,
        };
    }

    fn distance(from: Color, to: Color) usize {
        const n = @typeInfo(Color).@"enum".field_names.len;
        return (@as(usize, @backingInt(to)) + n - @backingInt(from) - 1) % n + 1;
    }

    fn compare(_: void, lhs: Color, rhs: Color) bool {
        return @backingInt(lhs) > @backingInt(rhs);
    }
};

fn part1(input: []const Color) !usize {
    var total: usize = 0;
    var current: Color = Color.r;

    for (input) |target| {
        total = total + Color.distance(current, target);
        current = target;
    }

    return total;
}

fn part2(allocator: std.mem.Allocator, input: []const Color) !usize {
    const sorted = try allocator.dupe(Color, input);
    defer allocator.free(sorted);
    std.mem.sort(Color, sorted, {}, Color.compare);

    return part1(sorted);
}
