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

const Instruction = union(enum) {
    static: Point(i64),
    relative: struct { delta: Point(i64), from: []const u8 },
    between: struct { a: []const u8, b: []const u8 },

    const Self = @This();

    const Line = struct { name: []const u8, instruction: Self };
    const Tokens = std.mem.TokenIterator(u8, .scalar);

    fn parse(line: []const u8) !Line {
        var it = std.mem.tokenizeScalar(u8, line, ' ');
        const name = try nextToken(&it);
        try expect(&it, "is");

        const kind = try nextToken(&it);
        const instruction: Self = if (std.mem.eql(u8, kind, "at"))
            .{ .static = try parsePoint(try nextToken(&it)) }
        else if (std.mem.eql(u8, kind, "between")) blk: {
            const a = try nextToken(&it);
            try expect(&it, "and");
            break :blk .{ .between = .{ .a = a, .b = try nextToken(&it) } };
        } else blk: {
            const delta = try parsePoint(kind);
            try expect(&it, "from");
            break :blk .{ .relative = .{ .delta = delta, .from = try nextToken(&it) } };
        };

        if (it.next() != null) return error.InvalidInstruction;
        return .{ .name = name, .instruction = instruction };
    }

    fn nextToken(it: *Tokens) ![]const u8 {
        return it.next() orelse error.InvalidInstruction;
    }

    fn expect(it: *Tokens, word: []const u8) !void {
        if (!std.mem.eql(u8, try nextToken(it), word)) return error.InvalidInstruction;
    }

    fn parsePoint(tok: []const u8) !Point(i64) {
        var parts = std.mem.splitScalar(u8, tok, ',');
        const x = try std.fmt.parseInt(i64, parts.next() orelse return error.InvalidInstruction, 10);
        const y = try std.fmt.parseInt(i64, parts.next() orelse return error.InvalidInstruction, 10);
        if (parts.next() != null) return error.InvalidInstruction;
        return .{ .x = x, .y = y };
    }
};

const InstructionMap = std.StringHashMap(std.ArrayList(Instruction));

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var instructions: InstructionMap = .init(init.gpa);
    defer {
        var values = instructions.valueIterator();
        while (values.next()) |list| {
            list.deinit(init.gpa);
        }
        instructions.deinit();
    }

    var lines = std.mem.splitScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \r");
        if (line.len == 0) {
            continue;
        }
        const parsed = try Instruction.parse(line);
        const entry = try instructions.getOrPut(parsed.name);
        if (!entry.found_existing) {
            entry.value_ptr.* = .empty;
        }
        try entry.value_ptr.append(init.gpa, parsed.instruction);
    }

    std.debug.print("Part 1: {f}\n", .{try part1(init.gpa, "SHOVEL", instructions)});
    // Part 2 doesn't work yet: resolve() only walks instructions forward, and
    // 'X' is only defined relative to BJHC, which has no instruction of its own.
    // The missing value has to be inferred by running an instruction backwards:
    //   X   is +29,-104 from BJHC
    //   DHM is +29,-104 from BJHC   => X == DHM
    //   PT  is between PTTCSG and DHM => DHM = 2*PT - PTTCSG (maybe +1 per axis,
    //                                    since 'between' floors the midpoint)
    // so solving 'between' for an unknown operand may be enough. If more
    // unknowns chain together, the general approach (per the subreddit) is to
    // treat the instructions as linear equations and use Gaussian elimination:
    // https://en.wikipedia.org/wiki/Gaussian_elimination
    // std.debug.print("Part 2: {f}\n", .{try part1(init.gpa, "X", instructions)});
}

// An edge is a specific (name -> instruction) choice; the pointer into the
// candidate list identifies it uniquely since the lists are never mutated.
const Visited = std.AutoHashMapUnmanaged(*const Instruction, void);
const ResolveError = error{ OutOfMemory, InstructionMissing, NoPath };
const Diagnostic = struct { missing: ?[]const u8 = null };

fn part1(gpa: std.mem.Allocator, target: []const u8, instructions: InstructionMap) !Point(i64) {
    var visited: Visited = .empty;
    defer visited.deinit(gpa);
    var diag: Diagnostic = .{};
    return resolve(gpa, target, instructions, &visited, &diag) catch |err| {
        if (diag.missing) |key| std.debug.print("no path to {s}: no instruction for {s}\n", .{ target, key });
        return err;
    };
}

fn resolve(gpa: std.mem.Allocator, target: []const u8, instructions: InstructionMap, visited: *Visited, diag: *Diagnostic) ResolveError!Point(i64) {
    const candidates = (instructions.get(target) orelse {
        diag.missing = target;
        return error.InstructionMissing;
    }).items;

    for (0..candidates.len) |i| {
        const edge = &candidates[i];
        const entry = try visited.getOrPut(gpa, edge);
        if (entry.found_existing) {
            continue;
        }
        defer _ = visited.remove(edge);

        return evaluate(gpa, edge.*, instructions, visited, diag) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue,
        };
    }
    return error.NoPath;
}

fn evaluate(gpa: std.mem.Allocator, instruction: Instruction, instructions: InstructionMap, visited: *Visited, diag: *Diagnostic) ResolveError!Point(i64) {
    return switch (instruction) {
        .static => |self| self,
        .relative => |self| (try resolve(gpa, self.from, instructions, visited, diag)).add(self.delta),
        .between => |self| {
            const a = try resolve(gpa, self.a, instructions, visited, diag);
            const b = try resolve(gpa, self.b, instructions, visited, diag);

            const newx = @divFloor(@max(a.x, b.x) - @min(a.x, b.x), 2) + @min(a.x, b.x);
            const newy = @divFloor(@max(a.y, b.y) - @min(a.y, b.y), 2) + @min(a.y, b.y);

            return .{ .x = newx, .y = newy };
        },
    };
}
