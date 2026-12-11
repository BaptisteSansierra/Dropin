//
//  GuestDataService.swift
//  Dropin
//
//  Created by baptiste sansierra on 10/12/26.
//
//  Guest data upgrade: the guest's places never mix with an account's data.
//    - Guest signs in: local data exported to a pending .dropin file (`stash`), then the local store is wiped
//    - Back to guest mode before signing in: the pending file is imported back (`restoreLocally`)
//    - Signed in, after a successful pull (`resolve`):
//        - account without places → pending file imported (pushed by the sync)
//        - otherwise → the user is asked (`prompt`): add to the account, or remove (export first offered)
//  Merge = import rules: categories / tags matched by name, identical places skipped.
//  The file keeps createdAt / importedAt / importSrc and the categories / tags used by no place,
//  the import never stamps them as imported: they don't come from a user import.
//  Guest mode disabled (feature flag): the file is ignored, left as is.
//

import Foundation

@MainActor
@Observable final class GuestDataService {

    enum Prompt: Equatable {
        /// "Add places from this device?", `count` places aren't in the account
        case add(count: Int)
        /// "Don't add" confirmation, `exported`: the file was shared ("Export first") at least once
        case confirmDiscard(count: Int, exported: Bool)
    }

    /// Alert to present, nil when nothing is asked
    var prompt: Prompt?
    /// "Export first": the pending file to share
    var exportURL: IdentifiableURL?

    /// A guest data file waits for an account (always false when guest mode is disabled)
    private(set) var isPending: Bool = false

    /// The guest data is being added: pending and nothing asked to the user (the "syncing" label shows it)
    var isAdding: Bool { isPending && prompt == nil && exportURL == nil }

    // MARK: - Private properties
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let exportService: ExportService
    @ObservationIgnored private let fetchPlaces: FetchPlaces
    @ObservationIgnored private let makeImporter: () -> ImportDropinService
    @ObservationIgnored private let sync: any SyncServicePausableProtocol
    @ObservationIgnored private let onImported: () -> Void
    @ObservationIgnored private let isEnabled: Bool
    @ObservationIgnored private var isResolving = false
    /// The pending file was shared at least once (share completed), reset when the file is removed
    @ObservationIgnored private var hasExported = false

    private var fileURL: URL {
        directory.appending(path: "dropin-guest-export").appendingPathExtension(DropinApp.strings.exportExtension)
    }

    /// Application Support: the file must outlive the app (killed between sign-in and resolution)
    static let defaultDirectory = URL.applicationSupportDirectory.appending(path: "GuestData", directoryHint: .isDirectory)

    init(directory: URL = GuestDataService.defaultDirectory,
         isEnabled: Bool = DropinApp.featureFlags.isGuestModeEnabled,
         exportService: ExportService,
         fetchPlaces: FetchPlaces,
         makeImporter: @escaping () -> ImportDropinService,
         sync: any SyncServicePausableProtocol,
         onImported: @escaping () -> Void) {
        self.directory = directory
        self.isEnabled = isEnabled
        self.exportService = exportService
        self.fetchPlaces = fetchPlaces
        self.makeImporter = makeImporter
        self.sync = sync
        self.onImported = onImported
        refreshPending()
    }

    // MARK: - Guest → auth flow
    /// Exports the local data to the pending file. No place: nothing is stashed (categories / tags alone are dropped).
    /// The caller wipes the local store afterwards.
    func stash() async throws {
        let places = try await fetchPlaces().filter { $0.isActive }
        guard !places.isEmpty else {
            Log.info("GuestDataService: no place to stash")
            return
        }
        let exported = try await exportService.execute(exportEmptyItems: true, exportMetadata: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: fileURL)
        try FileManager.default.moveItem(at: exported, to: fileURL)
        refreshPending()
        Log.info("GuestDataService: \(places.count) places stashed")
    }

    /// Back to guest mode without an account: the pending file goes back to the local store
    func restoreLocally() async {
        guard isPending else { return }
        do {
            try await importPendingFile()
            Log.info("GuestDataService: guest data restored")
        } catch {
            assertNoBug(error)
            Log.error("GuestDataService: restore failed: \(error)")
        }
    }

    // MARK: - Signed in
    /// Call after a successful pull: the account's places are local
    func resolve() async {
        guard isPending, !isResolving, prompt == nil, exportURL == nil else { return }
        isResolving = true
        defer { isResolving = false }
        do {
            let accountPlaces = try await fetchPlaces().filter { $0.isActive }
            if accountPlaces.isEmpty {
                Log.info("GuestDataService: empty account, guest data imported")
                try await importPendingFile()
                return
            }
            let export = try await makeImporter().read(fileURL)
            let count = export.places.filter { guestPlace in
                !accountPlaces.contains { $0.isIdentical(name: guestPlace.name, coords: guestPlace.coordinates) }
            }.count
            guard count > 0 else {
                Log.info("GuestDataService: every guest place is already in the account")
                removePendingFile()
                return
            }
            prompt = .add(count: count)
        } catch {
            assertNoBug(error)
            Log.error("GuestDataService: resolve failed: \(error)")
        }
    }

    /// "Add to my account"
    func addToAccount() async {
        prompt = nil
        do {
            try await importPendingFile()
        } catch {
            // Kept pending: asked again after the next sync
            assertNoBug(error)
            Log.error("GuestDataService: add to account failed: \(error)")
        }
    }

    /// "Don't add" → confirmation
    func askDiscard() {
        guard case .add(let count) = prompt else { return }
        prompt = .confirmDiscard(count: count, exported: hasExported)
    }

    /// Confirmation canceled → back to the first question
    func cancelDiscard() {
        guard case .confirmDiscard(let count, _) = prompt else { return }
        prompt = .add(count: count)
    }

    /// "Export first": shares the pending file, the confirmation comes back once the share sheet is closed
    func exportFirst() {
        guard isPending else { return }
        // trigger `sharing` = true
        exportURL = IdentifiableURL(url: fileURL)
    }

    /// Share sheet finished: a completed share switches the confirmation to its "exported" wording.
    /// Completed only means an activity ran (Save to Files, AirDrop...), "Remove" is still asked.
    func exportFinished(completed: Bool) {
        guard completed else { return }
        hasExported = true
        guard case .confirmDiscard(let count, _) = prompt else { return }
        prompt = .confirmDiscard(count: count, exported: true)
    }

    /// Confirmed: the guest data is dropped
    func discard() {
        prompt = nil
        removePendingFile()
        Log.info("GuestDataService: guest data discarded")
    }

    // MARK: - Private
    private func importPendingFile() async throws {
        let importer = makeImporter()
        let export = try await importer.read(fileURL)
        // One push at the end (signed in), nothing pushed in guest mode (sync stopped)
        try await sync.withPausedPushes {
            try await importer.import(export,
                                      tagImport: false,
                                      tagName: "",
                                      stampImportedPlaces: false,
                                      ignoreEmptyItems: false,
                                      progress: { _ in },
                                      canceled: {},
                                      completion: { places, duplicates, categories, tags in
                Log.info("GuestDataService: imported \(places) places (\(duplicates) duplicates), \(categories) categories, \(tags) tags")
            })
        }
        removePendingFile()
        onImported()
    }

    private func removePendingFile() {
        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            Log.error("GuestDataService: couldn't remove the pending file: \(error)")
        }
        hasExported = false
        refreshPending()
    }

    private func refreshPending() {
        isPending = isEnabled && FileManager.default.fileExists(atPath: fileURL.path)
    }
}
