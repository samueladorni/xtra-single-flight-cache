//
//  SingleFlightCacheTests.swift
//  StorageTests
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Testing
@testable import StorageData

struct SingleFlightCacheTests {
    private struct Unavailable: Error {}

    @Test
    func concurrentCallersShareOneLoad() async {
        let cache = SingleFlightCache<String, Int>()
        let loads = Counter()

        let results = await withTaskGroup(of: Int?.self) { group in
            for _ in 0..<50 {
                group.addTask {
                    try? await cache.value(for: "IMG_0001") {
                        loads.increment()
                        try await Task.sleep(for: .milliseconds(20))
                        return 42
                    }
                }
            }
            return await group.reduce(into: [Int?]()) { $0.append($1) }
        }

        #expect(results == Array(repeating: 42, count: 50))
        #expect(loads.value == 1)
        #expect(cache.peek("IMG_0001") == 42)
    }

    @Test
    func failuresAreNotCached() async throws {
        let cache = SingleFlightCache<String, Int>()

        await #expect(throws: Unavailable.self) {
            try await cache.value(for: "IMG_0001") { throw Unavailable() }
        }
        #expect(cache.peek("IMG_0001") == nil)

        let value = try await cache.value(for: "IMG_0001") { 7 }
        #expect(value == 7)
    }

    @Test(.timeLimit(.minutes(1)))
    func clearingDuringALoadDoesNotBringTheOldValueBack() async throws {
        let cache = SingleFlightCache<String, Int>()
        let (started, startedContinuation) = AsyncStream.makeStream(of: Void.self)
        let (release, releaseContinuation) = AsyncStream.makeStream(of: Void.self)

        let waiter = Task {
            try await cache.value(for: "IMG_0001") {
                startedContinuation.yield()
                for await _ in release { break }
                return 1
            }
        }
        for await _ in started { break }

        cache.removeAll()
        releaseContinuation.yield()

        let value = try await waiter.value
        #expect(value == 1)
        #expect(cache.peek("IMG_0001") == nil)
    }

    @Test
    func cancellingOneCallerDoesNotCancelTheSharedLoad() async throws {
        let cache = SingleFlightCache<String, Int>()
        let (started, startedContinuation) = AsyncStream.makeStream(of: Void.self)

        let impatient = Task {
            try await cache.value(for: "IMG_0001") {
                startedContinuation.yield()
                try await Task.sleep(for: .milliseconds(50))
                return 3
            }
        }
        for await _ in started { break }
        impatient.cancel()

        let patient = try await cache.value(for: "IMG_0001") { 0 }

        #expect(patient == 3)
    }

    // Why the cache is not a plain actor: an actor is reentrant, so a second caller runs
    // while the first is suspended in `load()` and starts its own load of the same key.
    @Test(.tags(.pitfall), .timeLimit(.minutes(1)))
    func aPlainActorCacheLoadsTheSameKeyTwice() async {
        let cache = NaiveActorCache()
        let loads = Counter()
        let bothLoading = Rendezvous(parties: 2)
        let load: @Sendable () async -> Int = {
            loads.increment()
            await bothLoading.arrive()
            return 1
        }

        async let first = cache.value(for: "IMG_0001", load: load)
        async let second = cache.value(for: "IMG_0001", load: load)
        _ = await (first, second)

        #expect(loads.value == 2)
    }
}

private actor NaiveActorCache {
    private var values: [String: Int] = [:]

    func value(for key: String, load: @Sendable () async -> Int) async -> Int {
        if let value = values[key] { return value }
        let value = await load()
        values[key] = value
        return value
    }
}
