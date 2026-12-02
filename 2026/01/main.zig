const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "input.txt";
    const input = try std.Io.Dir.cwd().readFileAlloc(init.io, path, init.gpa, .unlimited);
    defer init.gpa.free(input);

    var nums: std.ArrayList(i64) = .empty;
    defer nums.deinit(init.gpa);
    var it = std.mem.tokenizeAny(u8, input, " \t\r\n");
    while (it.next()) |tok| {
        try nums.append(init.gpa, try std.fmt.parseInt(i64, tok, 10));
    }

    std.debug.print("Part 1: {d}\n", .{try part1(init.gpa, nums)});
    std.debug.print("Part 2: {d}\n", .{try part2(init.gpa, nums)});
}

const Entry = std.AutoHashMap(i64, i64).Entry;

fn compareByValue(descending: bool, lhs: ?Entry, rhs: ?Entry) bool {
    const l = lhs orelse return false;
    const r = rhs orelse return true;
    return if (descending)
        l.value_ptr.* > r.value_ptr.*
    else
        l.value_ptr.* < r.value_ptr.*;
}

fn part1(allocator: std.mem.Allocator, input: std.ArrayList(i64)) !i64 {
    var occurrences: std.AutoHashMap(i64, i64) = .init(allocator);
    defer occurrences.deinit();

    for (input.items) |item| {
        try occurrences.put(item, (occurrences.get(item) orelse 0) + 1);
    }

    var largest: [4]?Entry = @splat(null);

    var entries = occurrences.iterator();
    while (entries.next()) |entry| {
        largest[3] = entry;
        std.mem.sort(?Entry, &largest, true, compareByValue);
    }

    var product: i64 = 1;
    for (largest[0..3]) |maybe_entry| {
        if (maybe_entry) |entry| {
            product *= entry.key_ptr.*;
        }
    }
    return product;
}

fn part2(allocator: std.mem.Allocator, input: std.ArrayList(i64)) !i64 {
    var occurrences: std.AutoHashMap(i64, i64) = .init(allocator);
    defer occurrences.deinit();

    for (input.items) |item| {
        try occurrences.put(item, (occurrences.get(item) orelse 0) + 1);
    }

    var smallest: [4]?Entry = @splat(null);

    var entries = occurrences.iterator();
    while (entries.next()) |entry| {
        smallest[3] = entry;
        std.mem.sort(?Entry, &smallest, false, compareByValue);
    }

    var product: i64 = 1;
    for (smallest[0..3]) |maybe_entry| {
        if (maybe_entry) |entry| {
            product *= entry.key_ptr.*;
        }
    }
    return product;
}
