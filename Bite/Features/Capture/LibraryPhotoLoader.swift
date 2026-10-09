import Foundation
import Observation
import PhotosUI
import SwiftUI

/// Loads a picked photo's original data, reporting progress while iCloud downloads it.
///
/// The system photo picker needs no library permission (PRD CAP-2). Live Photos load as
/// their still image.
@Observable
final class LibraryPhotoLoader {
    /// From 0 to 1 while loading; `nil` otherwise.
    private(set) var progress: Double?

    @ObservationIgnored private var loading: Progress?
    @ObservationIgnored private var polling: Task<Void, Never>?

    /// The photo's data, or `nil` when it couldn't be loaded or downloaded.
    func load(_ item: PhotosPickerItem) async -> Data? {
        progress = 0
        defer {
            polling?.cancel()
            polling = nil
            loading = nil
            progress = nil
        }
        return await withCheckedContinuation { continuation in
            let loading = item.loadTransferable(type: Data.self) { result in
                continuation.resume(returning: (try? result.get()) ?? nil)
            }
            self.loading = loading
            polling = Task { [weak self] in
                while !Task.isCancelled {
                    self?.progress = loading.fractionCompleted
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }
        }
    }

    /// Stops a download in progress.
    func cancel() {
        loading?.cancel()
    }
}
