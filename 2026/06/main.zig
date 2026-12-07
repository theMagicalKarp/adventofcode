const std = @import("std");

const Neighbors = struct {
    const Self = @This();

    buf: [4]u32 = undefined,
    len: u8 = 0,

    fn items(self: *const Self) []const u32 {
        return self.buf[0..self.len];
    }

    fn add(self: *Self, n: u32) !void {
        if (std.mem.indexOfScalar(u32, self.items(), n) != null) {
            return;
        }
        if (self.len == self.buf.len) {
            return error.TooManyNeighbors;
        }
        self.buf[self.len] = n;
        self.len += 1;
    }
};

const Graph = struct {
    const Self = @This();

    edges: std.AutoHashMap(u32, Neighbors),

    fn init(allocator: std.mem.Allocator) Self {
        return .{ .edges = .init(allocator) };
    }

    fn deinit(self: *Self) void {
        self.edges.deinit();
    }

    fn addDirected(self: *Self, from: u32, to: u32) !void {
        const entry = try self.edges.getOrPut(from);
        if (!entry.found_existing) {
            entry.value_ptr.* = .{};
        }
        try entry.value_ptr.add(to);
    }

    fn addEdge(self: *Self, a: u32, b: u32) !void {
        try self.addDirected(a, b);
        try self.addDirected(b, a);
    }

    fn corners(self: *Self) [4]u32 {
        var edges = self.edges.iterator();
        var toRerturn: [4]u32 = @splat(0);
        var index: usize = 0;

        while (edges.next()) |entry| {
            if (entry.value_ptr.*.len == 2) {
                toRerturn[index] = entry.key_ptr.*;
                index = index + 1;
            }
        }
        return toRerturn;
    }

    fn parse(allocator: std.mem.Allocator, input: []const u8) !Self {
        var graph: Self = .init(allocator);
        errdefer graph.deinit();

        var lines = std.mem.tokenizeAny(u8, input, "\r\n");
        while (lines.next()) |line| {
            const dash = std.mem.indexOfScalar(u8, line, '-') orelse return error.InvalidLine;
            const from = try std.fmt.parseInt(u32, line[0..dash], 10);
            var tos = std.mem.tokenizeScalar(u8, line[dash + 1 ..], ',');
            while (tos.next()) |tok| {
                try graph.addEdge(from, try std.fmt.parseInt(u32, tok, 10));
            }
        }
        return graph;
    }
};

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var graph: Graph = try .parse(init.gpa, input);
    defer graph.deinit();

    std.debug.print("Part 1: {d}\n", .{try part1(init.gpa, &graph)});
    const answer = try part2(init.gpa, &graph);
    std.debug.print("Part 2: {d},{d}\n", .{ answer.x, answer.y });
}

fn minDistance(allocator: std.mem.Allocator, graph: *const Graph, start: u32, goal: u32) !?u32 {
    var dist: std.AutoHashMap(u32, u32) = .init(allocator);
    defer dist.deinit();
    try dist.put(start, 0);

    var queue: std.ArrayList(u32) = .empty;
    defer queue.deinit(allocator);
    try queue.append(allocator, start);

    var i: usize = 0;
    while (i < queue.items.len) : (i += 1) {
        const node = queue.items[i];
        const d = dist.get(node).?;
        if (node == goal) {
            return d;
        }

        const neighbors = graph.edges.getPtr(node) orelse continue;
        for (neighbors.items()) |next| {
            if (dist.contains(next)) {
                continue;
            }
            try dist.put(next, d + 1);
            try queue.append(allocator, next);
        }
    }

    return null;
}

fn part1(allocator: std.mem.Allocator, graph: *Graph) !i64 {
    const corners = graph.corners();
    var nodes = graph.edges.keyIterator();

    while (nodes.next()) |node_ptr| {
        const node = node_ptr.*;
        if (try minDistance(allocator, graph, corners[0], node)) |first| {
            const equidistant = for (corners[1..]) |corner| {
                if (try minDistance(allocator, graph, corner, node)) |dist| {
                    if (dist != first) {
                        break false;
                    }
                } else {
                    break false;
                }
            } else true;

            if (equidistant) {
                return node;
            }
        }
    }

    return 0;
}

const Point = struct {
    x: i64,
    y: i64,

    fn sub(a: Point, b: Point) Point {
        return .{ .x = a.x - b.x, .y = a.y - b.y };
    }
};

const orientations = [_][4]i64{
    .{ 1, 0, 0, 1 },
    .{ 0, -1, 1, 0 },
    .{ -1, 0, 0, -1 },
    .{ 0, 1, -1, 0 },
    .{ -1, 0, 0, 1 },
    .{ 0, 1, 1, 0 },
    .{ 1, 0, 0, -1 },
    .{ 0, -1, -1, 0 },
};

fn transform(m: [4]i64, p: Point) Point {
    return .{
        .x = m[0] * p.x + m[1] * p.y,
        .y = m[2] * p.x + m[3] * p.y,
    };
}

fn localCoords(allocator: std.mem.Allocator, graph: *const Graph, a: u32, b: u32, width: i64, node: u32) !Point {
    const da: i64 = (try minDistance(allocator, graph, a, node)) orelse return error.Disconnected;
    const db: i64 = (try minDistance(allocator, graph, b, node)) orelse return error.Disconnected;
    return .{
        .x = @divExact(da - db + width, 2),
        .y = @divExact(da + db - width, 2),
    };
}

fn place(mat: [4]i64, scale: i64, origin: Point, anchor: Point, p: Point) Point {
    const r = transform(mat, p.sub(origin));
    return .{
        .x = anchor.x + scale * r.x,
        .y = anchor.y + scale * r.y,
    };
}

fn part2(allocator: std.mem.Allocator, graph: *Graph) !Point {
    const corners = graph.corners();
    const a = corners[0];

    var b = corners[1];
    var width: i64 = (try minDistance(allocator, graph, a, b)) orelse return error.Disconnected;
    for (corners[2..]) |corner| {
        const d: i64 = (try minDistance(allocator, graph, a, corner)) orelse return error.Disconnected;
        if (d < width) {
            b = corner;
            width = d;
        }
    }

    // hardcoded requirements of part2
    const goalID = 2026;
    const ids = [_]u32{ 1, 2, 3 };
    const targets = [_]Point{
        .{ .x = 47, .y = 30 },
        .{ .x = 29, .y = 59 },
        .{ .x = 56, .y = 35 },
    };

    var local: [ids.len]Point = undefined;
    for (ids, &local) |id, *p| {
        p.* = try localCoords(allocator, graph, a, b, width, id);
    }
    const goal = try localCoords(allocator, graph, a, b, width, goalID);

    for (orientations) |m| {
        const v = transform(m, local[1].sub(local[0]));
        const t = targets[1].sub(targets[0]);

        const num = if (v.x != 0) t.x else t.y;
        const den = if (v.x != 0) v.x else v.y;
        const scale = std.math.divExact(i64, num, den) catch continue;
        if (scale <= 0) {
            continue;
        }

        const fits = for (local, targets) |p, q| {
            if (!std.meta.eql(place(m, scale, local[0], targets[0], p), q)) {
                break false;
            }
        } else true;

        if (fits) {
            return place(m, scale, local[0], targets[0], goal);
        }
    }

    return error.NoOrientation;
}
