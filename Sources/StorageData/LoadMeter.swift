//
//  LoadMeter.swift
//  StorageData
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Synchronization

public final class LoadMeter: Sendable {
    public struct Snapshot: Equatable, Sendable {
        public var requests: Int
        public var loads: Int
        public var inFlight: Int
        public var peakInFlight: Int

        public init(requests: Int = 0, loads: Int = 0, inFlight: Int = 0, peakInFlight: Int = 0) {
            self.requests = requests
            self.loads = loads
            self.inFlight = inFlight
            self.peakInFlight = peakInFlight
        }
    }

    private let state = Mutex(Snapshot())

    public init() {}

    public var snapshot: Snapshot {
        state.withLock { $0 }
    }

    public func reset() {
        state.withLock { state in
            // Loads still running will report back: keep counting them.
            state = Snapshot(inFlight: state.inFlight, peakInFlight: state.inFlight)
        }
    }

    func recordRequest() {
        state.withLock { $0.requests += 1 }
    }

    func loadStarted() {
        state.withLock { state in
            state.loads += 1
            state.inFlight += 1
            state.peakInFlight = max(state.peakInFlight, state.inFlight)
        }
    }

    func loadFinished() {
        state.withLock { $0.inFlight -= 1 }
    }
}
