//
//  StorageScanApp.swift
//  StorageScan
//
//  Created by Samuel Adorni on 27/11/2026.
//

import SwiftUI
import StorageData
import StoragePresentation

@main
struct StorageScanApp: App {
    @State private var viewModel = CompositionRoot.makeLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            LibraryScreen(viewModel: viewModel, meter: CompositionRoot.meter)
        }
    }
}

enum CompositionRoot {
    static let meter = LoadMeter()

    static func makeLibraryViewModel() -> LibraryViewModel {
        // Swap SimulatedMediaSource for PhotoKitMediaSource to read a real library.
        let source = MeteredMediaSource(SimulatedMediaSource(), meter: meter)
        let sizes = CachedMediaSizeRepository(source: source, meter: meter)
        return LibraryViewModel(library: SimulatedMediaLibrary(), sizes: sizes)
    }
}
