//! The project's principles as context for a model request (D17.1): the Spec records request and the Plan request, and no
//! other. They are the principle files the registry captured. The Spec request gives them unnumbered, so no record can cite
//! one; the Plan request numbers each, because its answer holds a row for each file.
const std = @import("std");
const packets = @import("model_input_packet.zig");
const registry = @import("principle_registry.zig");
const session = @import("specification_session.zig");

pub const Error = packets.Error || @import("strict_json.zig").Error;

/// One principle file's text, as captured.
const Principle = struct { text: []const u8 };

/// One principle file as the Plan request shows it: the number of its row in the answer and its text as captured. No path
/// goes to the model; the engine owns which file each number is.
const NumberedPrinciple = struct { number: u32, text: []const u8 };

/// Whether the request in flight is the records request and the project has principles to give it.
/// The brief, entities, scenarios and repair requests never carry them.
pub fn carried(current: session.Session, principles: registry.Registry) bool {
    return current.completed == session.records_index and !session.scenarioPhase(current) and principles.sources.len != 0;
}

/// A request with every principle file added, in the registry's order: the Spec records request.
pub fn carry(allocator: std.mem.Allocator, base: *const packets.Packet, principles: registry.Registry) Error!*packets.Packet {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const files = try arena.allocator().alloc(Principle, principles.sources.len);
    for (principles.sources, files) |source, *file| file.* = .{ .text = source.bytes };
    return packets.withContext([]const Principle, allocator, base, "principles", files);
}

/// A request with every principle file added, in the registry's order, each with its row number: the Plan request. The first
/// file is number `first`, and each later one the next, so the numbers continue those of the rows before.
pub fn carryNumbered(allocator: std.mem.Allocator, base: *const packets.Packet, principles: registry.Registry, first: u32) Error!*packets.Packet {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const files = try arena.allocator().alloc(NumberedPrinciple, principles.sources.len);
    for (principles.sources, files, 0..) |source, *file, index| file.* = .{ .number = first + @as(u32, @intCast(index)), .text = source.bytes };
    return packets.withContext([]const NumberedPrinciple, allocator, base, "principles", files);
}
