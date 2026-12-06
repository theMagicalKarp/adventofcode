const std = @import("std");

fn atPos(value: i64, pos: i64) u8 {
    return @intCast(@mod(@divFloor(value, std.math.pow(i64, 10, pos)), 10));
}

fn digits(value: i64) usize {
    if (value == 0) {
        return 1;
    }
    return @as(usize, std.math.log10_int(@abs(value))) + 1;
}

fn toOctal(value: i64) i64 {
    var n = value;
    var result: i64 = 0;
    var place: i64 = 1;
    while (n > 0) : (n = @divFloor(n, 8)) {
        result += @mod(n, 8) * place;
        place *= 10;
    }
    return result;
}

const Button = union(enum) {
    empty,
    oct,
    bksp,
    append: u8,
    mul: u8,
    div: u8,
    replace: struct { from: u8, to: u8 },

    const Self = @This();

    fn parse(tok: []const u8) !Button {
        if (tok.len < 3 or tok[0] != '[' or tok[tok.len - 1] != ']') {
            return error.InvalidOp;
        }
        const s = tok[1 .. tok.len - 1];

        if (std.mem.eql(u8, s, "oct")) {
            return .oct;
        }
        if (std.mem.eql(u8, s, "bksp")) {
            return .bksp;
        }

        if (std.mem.indexOf(u8, s, "->")) |i| {
            return .{ .replace = .{ .from = s[0] - '0', .to = s[i + 2] - '0' } };
        }

        const num = std.fmt.parseInt;
        return switch (s[0]) {
            '*' => .{ .mul = try num(u8, s[1..], 10) },
            '/' => .{ .div = try num(u8, s[1..], 10) },
            '0'...'9' => .{ .append = try num(u8, s, 10) },
            else => error.InvalidOp,
        };
    }

    fn press(self: Self, value: i64) i64 {
        return switch (self) {
            .empty => value,
            .oct => toOctal(value),
            .bksp => @divFloor(value, 10),
            .append => |x| value * 10 + x,
            .mul => |x| value * x,
            .div => |x| @divFloor(value, x),
            .replace => |x| {
                var result = value;
                for (0..digits(value)) |i| {
                    const pos: u8 = atPos(value, @intCast(i));
                    if (pos == x.from) {
                        const delta = @as(i64, x.to) - @as(i64, x.from);
                        result += delta * std.math.pow(i64, 10, @intCast(i));
                    }
                }
                return result;
            },
        };
    }
};

pub fn Product(comptime T: type, comptime k: usize) type {
    return struct {
        const Self = @This();
        items: []const T,
        current: [k]usize,
        size: usize,
        done: bool,

        pub fn init(items: []const T) Self {
            return .{
                .items = items,
                .current = @splat(0),
                .size = items.len,
                .done = k > 0 and items.len == 0,
            };
        }

        pub fn next(self: *Self) ?[k]T {
            if (self.done) {
                return null;
            }
            var result: [k]T = undefined;
            for (self.current, 0..) |index, j| {
                result[j] = self.items[index];
            }
            var i: usize = k;
            while (i > 0) {
                i -= 1;
                if (self.current[i] < self.size - 1) {
                    self.current[i] += 1;
                    for (i + 1..k) |j| {
                        self.current[j] = 0;
                    }
                    return result;
                }
            }
            self.done = true;
            return result;
        }
    };
}

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var buttons: std.ArrayList(Button) = .empty;
    defer buttons.deinit(init.gpa);

    var toks = std.mem.tokenizeAny(u8, input, " \r\n");
    try buttons.append(init.gpa, Button.empty);
    while (toks.next()) |tok| {
        try buttons.append(init.gpa, try Button.parse(tok));
    }

    std.debug.print("Part 1: {d}\n", .{try part1(init.gpa, buttons)});
    std.debug.print("Part 2: {d}\n", .{try part2(init.gpa, buttons)});
}

fn part1(allocator: std.mem.Allocator, buttons: std.ArrayList(Button)) !i64 {
    var products: Product(Button, 3) = .init(buttons.items);

    var solutions: std.AutoHashMap(i64, void) = .init(allocator);
    defer solutions.deinit();

    var total: i64 = 0;
    while (products.next()) |product| {
        var value: i64 = 0;

        for (product) |button| {
            value = button.press(value);
        }

        if (!solutions.contains(value)) {
            try solutions.put(value, {});
            total = total + value;
        }
    }

    return total;
}

fn part2(allocator: std.mem.Allocator, buttons: std.ArrayList(Button)) !i64 {
    var solutions: std.AutoHashMap(i64, void) = .init(allocator);
    defer solutions.deinit();
    try solutions.put(0, {});

    var queue: std.ArrayList(i64) = .empty;
    defer queue.deinit(allocator);
    try queue.append(allocator, 0);

    var total: i64 = 0;

    var i: usize = 0;
    while (i < queue.items.len) : (i += 1) {
        const v = queue.items[i];
        for (buttons.items) |b| {
            const n = b.press(v);
            if (n > 9999 or solutions.contains(n)) {
                continue;
            }

            try solutions.put(n, {});
            try queue.append(allocator, n);
            total = total + n;
        }
    }

    return total;
}
