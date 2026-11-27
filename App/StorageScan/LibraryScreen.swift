//
//  LibraryScreen.swift
//  StorageScan
//
//  Created by Samuel Adorni on 27/11/2026.
//

import SwiftUI
import StorageData
import StorageDomain
import StoragePresentation

struct LibraryScreen: View {
    @Bindable var viewModel: LibraryViewModel
    let meter: LoadMeter

    var body: some View {
        NavigationStack {
            List {
                totalSection
                statisticsSection
                itemsSection
            }
            .navigationTitle("Storage")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear cache", systemImage: "arrow.counterclockwise") {
                        viewModel.clearCache()
                        meter.reset()
                    }
                }
            }
            .overlay {
                if case let .failed(message) = viewModel.phase {
                    ContentUnavailableView("Library unavailable", systemImage: "photo.badge.exclamationmark", description: Text(message))
                }
            }
            .task { await viewModel.load() }
        }
    }

    private var totalSection: some View {
        Section {
            LabeledContent("Total") {
                if let total = viewModel.total {
                    Text(total.bytes.formatted(.byteCount(style: .file)))
                        .monospacedDigit()
                } else if viewModel.isComputingTotal {
                    ProgressView()
                } else {
                    Text("Not computed")
                        .foregroundStyle(.secondary)
                }
            }
            if let total = viewModel.total, total.failed > 0 {
                LabeledContent("Unreadable items", value: total.failed.formatted())
            }
            Stepper("Parallel loads: \(viewModel.maxConcurrentLoads)", value: $viewModel.maxConcurrentLoads, in: 1...16)
            if viewModel.isComputingTotal {
                Button("Cancel", role: .cancel) { viewModel.cancelTotal() }
            } else {
                Button("Compute total") { viewModel.computeTotal() }
                    .disabled(viewModel.items.isEmpty)
            }
        } footer: {
            Text("Rows load their own size while the total runs. Each item is still read once.")
        }
    }

    private var statisticsSection: some View {
        Section("Loads") {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                let snapshot = meter.snapshot
                Grid(alignment: .leading, verticalSpacing: 6) {
                    statisticRow("Requests", snapshot.requests)
                    statisticRow("Loads", snapshot.loads)
                    statisticRow("In flight", snapshot.inFlight)
                    statisticRow("Peak in flight", snapshot.peakInFlight)
                }
            }
        }
    }

    private func statisticRow(_ title: String, _ value: Int) -> some View {
        GridRow {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value.formatted())
                .monospacedDigit()
                .gridColumnAlignment(.trailing)
        }
    }

    private var itemsSection: some View {
        Section("\(viewModel.items.count) items") {
            ForEach(viewModel.items) { item in
                MediaRow(item: item, size: viewModel.rowSizes[item.id])
                    .task { await viewModel.rowAppeared(item) }
            }
        }
    }
}

private struct MediaRow: View {
    let item: MediaItem
    let size: Int64?

    var body: some View {
        HStack {
            Label(item.title, systemImage: item.kind == .video ? "video" : "photo")
            Spacer()
            if let size {
                Text(size.formatted(.byteCount(style: .file)))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }
}

#Preview {
    LibraryScreen(viewModel: CompositionRoot.makeLibraryViewModel(), meter: CompositionRoot.meter)
}
