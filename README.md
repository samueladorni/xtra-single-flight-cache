# Single Flight Cache

A cache that runs at most one load per key, a bounded task group to sum thousands of slow reads, and a SwiftUI app that shows both at work.

## The story

[Distill](https://astrall.app) helps people clean up their photo library, and the first thing it shows is how much space they can free. Each asset's size comes from `PHAssetResource`, which answers synchronously and can take a few hundred milliseconds.

The first version had two problems. The list rows and the "total" header asked for the same sizes at the same time, so most assets were read twice. And the total started one task per asset: on a large library that parked hundreds of threads inside PhotoKit and the system killed the app.

The fix has two parts, and I'm keeping them here because both apply to any expensive, cacheable read.

## What is interesting

**One load per key.** `SingleFlightCache` keeps the cached values and the loads in progress behind the same `Mutex`. The check and the registration of a new load happen under one lock, so there is no window where two callers both miss and both start a load. Late callers await the task that is already running.

**Why not just an actor.** It's the first thing I tried. An actor is reentrant: while the first caller is suspended in `await load()`, the second caller runs, misses the cache and starts its own load. One of the tests shows exactly this with a naive actor cache, and it's the reason the real one is a `Sendable` final class with a `Mutex`.

**A peek that never suspends.** `peek(_:)` is synchronous, so a SwiftUI row can show a cached size while it renders, without a task or a placeholder flash.

**Details that matter.** Failures are not cached. Cancelling one caller does not cancel a load other callers are waiting on. `removeAll()` bumps a generation number, so a load that started before the reset can't write a stale value back.

**Bounded concurrency.** `ComputeTotalSizeUseCase` uses a sliding window over a task group: it starts `maxConcurrent` loads, and starts the next one each time one finishes. It stops starting new work when cancelled and returns the partial total. Items that fail are counted separately instead of failing the whole sum.

## The demo app

The app lists 600 simulated media items with deterministic sizes and latencies. Rows load their own size while "Compute total" runs, and a live panel shows requests, actual loads, loads in flight and the peak. Requests climb faster than loads, and the peak never exceeds the window chosen with the stepper. `PhotoKitMediaSource` is the source used against a real library.

## Structure

```
Sources/
  StorageDomain/        MediaItem, TotalSize, repository protocols, ComputeTotalSizeUseCase
  StorageData/          SingleFlightCache, CachedMediaSizeRepository, media sources, LoadMeter
  StoragePresentation/  LibraryViewModel (@Observable, MainActor by default)
App/
  StorageScan/          SwiftUI views and the composition root
Tests/
  StorageTests/
```

## Tests

- 50 concurrent callers on the same key produce exactly one load;
- the naive actor cache is tagged `.pitfall` and uses a `Rendezvous` actor that only lets loads continue once two of them have started, which makes the reentrancy bug deterministic instead of flaky;
- AsyncStream pairs (`makeStream`) are used as gates to pause a load at a known point, clear the cache, then let it finish;
- the window is checked with parameterized arguments `[1, 2, 4, 8]` against the peak recorded by `LoadMeter`;
- tests that depend on real time carry a `.timing` tag, so they can be filtered out on a slow CI machine.

## Running

Requires Xcode 26 or later.

- App: open `App/StorageScan.xcodeproj` and run the `StorageScan` scheme on an iOS 26 simulator.
- Tests: `swift test` from the repository root, or open `Package.swift` in Xcode and press Cmd+U.

## License

MIT
