//
//  SingleFlightCache.swift
//  StorageData
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Synchronization

/// Caches values per key and runs at most one load per key at a time.
///
/// Callers asking for a key that is already loading wait for that same load instead of starting
/// another one. `peek` never suspends, so a view can read a cached value while it renders.
///
/// The load runs in its own task: cancelling one caller does not cancel work other callers are
/// waiting on. Failures are not cached.
public final class SingleFlightCache<Key: Hashable & Sendable, Value: Sendable>: Sendable {
    private struct State {
        var values: [Key: Value] = [:]
        var inFlight: [Key: Task<Value, any Error>] = [:]
        // Bumped by removeAll(), so loads started before it can't write stale values back.
        var generation = 0
    }

    private enum Lookup: Sendable {
        case hit(Value)
        case wait(Task<Value, any Error>)
    }

    private let state = Mutex(State())

    public init() {}

    public func peek(_ key: Key) -> Value? {
        state.withLock { $0.values[key] }
    }

    public func value(
        for key: Key,
        load: @escaping @Sendable () async throws -> Value
    ) async throws -> Value {
        // The check and the registration of the new task happen under the same lock:
        // there is no window in which two callers can both miss and both start a load.
        let lookup: Lookup = state.withLock { state in
            if let value = state.values[key] {
                return .hit(value)
            }
            if let task = state.inFlight[key] {
                return .wait(task)
            }
            let generation = state.generation
            let task = Task {
                try await self.run(load, for: key, generation: generation)
            }
            state.inFlight[key] = task
            return .wait(task)
        }

        switch lookup {
        case let .hit(value):
            return value
        case let .wait(task):
            return try await task.value
        }
    }

    public func removeAll() {
        state.withLock { state in
            state.values.removeAll()
            state.inFlight.removeAll()
            state.generation += 1
        }
    }

    private func run(
        _ load: @Sendable () async throws -> Value,
        for key: Key,
        generation: Int
    ) async throws -> Value {
        do {
            let value = try await load()
            state.withLock { state in
                guard state.generation == generation else { return }
                state.values[key] = value
                state.inFlight[key] = nil
            }
            return value
        } catch {
            state.withLock { state in
                guard state.generation == generation else { return }
                state.inFlight[key] = nil
            }
            throw error
        }
    }
}
