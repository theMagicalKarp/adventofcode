const std = @import("std");

pub fn Point(comptime T: type) type {
    return struct {
        x: T,
        y: T,

        const Self = @This();

        pub fn hash(self: Self) u64 {
            var h = std.hash.Wyhash.init(0);
            h.update(std.mem.asBytes(&self.x));
            h.update(std.mem.asBytes(&self.y));
            return h.final();
        }

        pub fn eql(a: Self, b: Self) bool {
            return a.x == b.x and a.y == b.y;
        }

        pub fn format(this: Self, writer: *std.Io.Writer) !void {
            try writer.print("Point({any}, {any})", .{ this.x, this.y });
        }

        pub fn add(this: Self, value: Self) Self {
            return Self{ .x = this.x + value.x, .y = this.y + value.y };
        }
        pub fn sub(this: Self, value: Self) Self {
            return Self{ .x = this.x - value.x, .y = this.y - value.y };
        }
    };
}

pub fn hasTrees(trees: *const std.AutoHashMap(Position, void), positions: [4]Position) bool {
    for (positions) |position| {
        if (!trees.contains(position)) {
            return false;
        }
    }
    return true;
}

const Position = Point(usize);

const Square = struct {
    from: Position,
    to: Position,
    const Self = @This();

    pub fn empty(self: Self) bool {
        return self.from.x >= self.to.x or self.from.y >= self.to.y;
    }

    pub fn width(self: Self) usize {
        return @max(self.to.x - self.from.x, 0);
    }

    pub fn corners(self: Self, rotation: usize) [4]Position {
        return [4]Position{
            self.from.add(.{ .x = rotation, .y = 0 }),
            .{ .x = self.to.x, .y = self.from.y + rotation },
            self.to.sub(.{ .x = rotation, .y = 0 }),
            .{ .x = self.from.x, .y = self.to.y - rotation },
        };
    }

    pub fn gridAlignmentCount(self: Self, trees: *const std.AutoHashMap(Position, void), rotations: usize) i64 {
        var total: i64 = 0;

        for (0..rotations) |i| {
            if (hasTrees(trees, self.corners(i))) {
                total = total + 1;
            }
        }

        return total;
    }

    pub fn subSquares(self: Self) [4]Square {
        return [4]Square{
            .{ .from = self.from, .to = self.to.sub(.{ .x = 1, .y = 1 }) },
            .{ .from = self.from.add(.{ .x = 1, .y = 0 }), .to = self.to.sub(.{ .x = 0, .y = 1 }) },
            .{ .from = self.from.add(.{ .x = 0, .y = 1 }), .to = self.to.sub(.{ .x = 1, .y = 0 }) },
            .{ .from = self.from.add(.{ .x = 1, .y = 1 }), .to = self.to },
        };
    }
};

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var trees: std.AutoHashMap(Position, void) = .init(init.gpa);
    defer trees.deinit();

    var lines = std.mem.tokenizeAny(u8, input, " \t\r\n");
    var row: usize = 0;
    while (lines.next()) |line| {
        for (line, 0..) |token, col| {
            if (token == '#') {
                try trees.put(Position{ .x = col, .y = row }, {});
            }
        }
        row = row + 1;
    }

    const square = Square{
        .from = .{ .x = 0, .y = 0 },
        .to = .{ .x = row - 1, .y = row - 1 },
    };

    var seen: std.AutoHashMap(Square, void) = .init(init.gpa);
    defer seen.deinit();

    std.debug.print("Part 1: {d}\n", .{try part1(&trees, &seen, square)});
    seen.clearRetainingCapacity();
    std.debug.print("Part 2: {d}\n", .{try part2(&trees, &seen, square)});
}

fn part1(trees: *const std.AutoHashMap(Position, void), seen: *std.AutoHashMap(Square, void), square: Square) !i64 {
    if (square.empty()) {
        return 0;
    }

    const entry = try seen.getOrPut(square);
    if (entry.found_existing) {
        return 0;
    }

    var count: i64 = square.gridAlignmentCount(trees, 1);

    for (square.subSquares()) |subSquare| {
        count += try part1(trees, seen, subSquare);
    }

    return count;
}

fn part2(trees: *const std.AutoHashMap(Position, void), seen: *std.AutoHashMap(Square, void), square: Square) !i64 {
    if (square.empty()) {
        return 0;
    }

    const entry = try seen.getOrPut(square);
    if (entry.found_existing) {
        return 0;
    }

    var count: i64 = square.gridAlignmentCount(trees, square.width());

    for (square.subSquares()) |subSquare| {
        count += try part2(trees, seen, subSquare);
    }

    return count;
}
