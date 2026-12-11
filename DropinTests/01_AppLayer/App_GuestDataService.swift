//
//  App_GuestDataService.swift
//  DropinTests
//
//  Created by baptiste sansierra on 10/12/26.
//
//  Guest data upgrade: stash, restore, resolve (empty account / prompt / nothing new), discard,
//  metadata and empty items kept, feature flag.
//

import Foundation
import CoreLocation
import Testing
@testable import Dropin

@MainActor
struct App_GuestDataService {

    private let generalRepo = MockGeneralRepository()
    private let placeRepo = MockPlaceRepository()
    private let categoryRepo = MockCategoryRepository()
    private let tagRepo = MockTagRepository()
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "GuestDataTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    private final class Counter { var value = 0 }

    /// Same settings as ImportDropinService
    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func makeService(isEnabled: Bool = true, onImported: @escaping () -> Void = {}) -> GuestDataService {
        let placeRepo = placeRepo, categoryRepo = categoryRepo, tagRepo = tagRepo, generalRepo = generalRepo
        return GuestDataService(
            directory: directory,
            isEnabled: isEnabled,
            exportService: ExportService(fetchPlaces: FetchPlaces(repository: placeRepo),
                                         fetchCategories: FetchCategories(repository: categoryRepo),
                                         fetchTags: FetchTags(repository: tagRepo)),
            fetchPlaces: FetchPlaces(repository: placeRepo),
            makeImporter: {
                ImportDropinService(saveContext: SaveContext(repository: generalRepo),
                                    rollbackContext: RollbackContext(repository: generalRepo),
                                    fetchPlaces: FetchPlaces(repository: placeRepo),
                                    fetchCategories: FetchCategories(repository: categoryRepo),
                                    fetchTags: FetchTags(repository: tagRepo),
                                    upsertPlace: UpsertPlace(repository: placeRepo),
                                    upsertCategory: UpsertCategory(repository: categoryRepo),
                                    upsertTag: UpsertTag(repository: tagRepo))
            },
            sync: StubSyncService(),
            onImported: onImported)
    }

    private func addPlace(_ name: String, _ coordinates: CLLocationCoordinate2D) async throws {
        let place = Place(id: UUID(), name: name, coordinates: coordinates, address: "", tags: [])
        try await placeRepo.upsert(place, shouldSave: false)
    }

    /// The guest signed in: the local store is wiped after the stash
    private func wipe() async throws {
        try await placeRepo.clearTable()
        try await categoryRepo.clearTable()
        try await tagRepo.clearTable()
    }

    private var paris: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: 48.8566, longitude: 2.3522) }
    private var rome: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: 41.9028, longitude: 12.4964) }

    // MARK: - stash / restore

    @Test func stashWithoutPlacesWritesNothing() async throws {
        let service = makeService()
        try await service.stash()
        #expect(!service.isPending)
    }

    @Test func stashThenRestoreLocally() async throws {
        try await addPlace("Café", paris)
        try await addPlace("Trattoria", rome)
        let service = makeService()
        try await service.stash()
        #expect(service.isPending)
        try await wipe()

        await service.restoreLocally()
        #expect(!service.isPending)
        #expect(try await placeRepo.fetch().map(\.name).sorted() == ["Café", "Trattoria"])
    }

    // MARK: - resolve

    @Test func emptyAccountImportsWithoutAsking() async throws {
        try await addPlace("Café", paris)
        let imported = Counter()
        let service = makeService(onImported: { imported.value += 1 })
        try await service.stash()
        try await wipe()

        await service.resolve()
        #expect(service.prompt == nil)
        #expect(!service.isPending)
        #expect(imported.value == 1)
        #expect(try await placeRepo.fetch().map(\.name) == ["Café"])
    }

    @Test func accountWithPlacesAsksForTheNewOnesOnly() async throws {
        try await addPlace("Café", paris)
        try await addPlace("Trattoria", rome)
        let service = makeService()
        try await service.stash()
        try await wipe()
        // Pulled from the account: the same café (case ignored) and another place
        try await addPlace("CAFÉ", paris)
        try await addPlace("Bakery", rome)

        await service.resolve()
        #expect(service.prompt == .add(count: 1))
        #expect(service.isPending)

        await service.addToAccount()
        #expect(service.prompt == nil)
        #expect(!service.isPending)
        // Import rules: the identical café is skipped
        #expect(try await placeRepo.fetch().map(\.name).sorted() == ["Bakery", "CAFÉ", "Trattoria"])
    }

    @Test func everyPlaceInTheAccountDropsTheFile() async throws {
        try await addPlace("Café", paris)
        let service = makeService()
        try await service.stash()
        // Not wiped: the account holds the same place

        await service.resolve()
        #expect(service.prompt == nil)
        #expect(!service.isPending)
        #expect(try await placeRepo.fetch().count == 1)
    }

    // MARK: - metadata / empty items

    @Test func restoreKeepsCreationAndImportInfoAndEmptyItems() async throws {
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let mapstrImport = Date(timeIntervalSince1970: 1_710_000_000)
        var fromMapstr = Place(id: UUID(), name: "Café", coordinates: paris, address: "", tags: [],
                               importedAt: mapstrImport, importSrc: .mapstr)
        fromMapstr.createdAt = created
        var ownPlace = Place(id: UUID(), name: "Trattoria", coordinates: rome, address: "", tags: [])
        ownPlace.createdAt = created
        try await placeRepo.upsert(fromMapstr, shouldSave: false)
        try await placeRepo.upsert(ownPlace, shouldSave: false)
        // Used by no place
        try await categoryRepo.upsert(Dropin.Category(name: "Empty category", color: "#000000", icon: Icon.mock), shouldSave: false)
        try await tagRepo.upsert(Dropin.Tag(name: "Empty tag", color: "#000000"), shouldSave: false)

        let service = makeService()
        let beforeStash = Date()
        try await service.stash()
        try await wipe()
        await service.restoreLocally()

        let places = try await placeRepo.fetch()
        let cafe = try #require(places.first { $0.name == "Café" })
        let trattoria = try #require(places.first { $0.name == "Trattoria" })
        #expect(cafe.createdAt == created)
        #expect(cafe.updatedAt >= beforeStash)
        // Never stamped as a dropin import: the file's values are kept
        #expect(cafe.importSrc == .mapstr)
        #expect(cafe.importedAt == mapstrImport)
        #expect(trattoria.createdAt == created)
        #expect(trattoria.importSrc == nil)
        #expect(trattoria.importedAt == nil)
        #expect(try await categoryRepo.fetch().map(\.name) == ["Empty category"])
        #expect(try await tagRepo.fetch().map(\.name) == ["Empty tag"])
    }

    // MARK: - export options

    @Test func defaultExportSkipsEmptyItemsAndMetadata() async throws {
        let used = Dropin.Category(name: "Used", color: "#000000", icon: Icon.mock)
        try await categoryRepo.upsert(used, shouldSave: false)
        try await categoryRepo.upsert(Dropin.Category(name: "Empty", color: "#000000", icon: Icon.mock), shouldSave: false)
        try await tagRepo.upsert(Dropin.Tag(name: "Empty tag", color: "#000000"), shouldSave: false)
        try await placeRepo.upsert(Place(id: UUID(), name: "Café", coordinates: paris, address: "", tags: [], category: used,
                                         importedAt: .now, importSrc: .mapstr), shouldSave: false)
        let exportService = ExportService(fetchPlaces: FetchPlaces(repository: placeRepo),
                                          fetchCategories: FetchCategories(repository: categoryRepo),
                                          fetchTags: FetchTags(repository: tagRepo))

        let url = try await exportService.execute()
        let data = try Data(contentsOf: url)
        let export = try decoder.decode(DropinInOut.self, from: data)
        #expect(export.categories.map(\.name) == ["Used"])
        #expect(export.tags.isEmpty)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(!json.contains("createdAt"))
        #expect(!json.contains("importedAt"))
        #expect(!json.contains("importSrc"))

        let full = try await exportService.execute(exportEmptyItems: true, exportMetadata: true)
        let fullExport = try decoder.decode(DropinInOut.self, from: Data(contentsOf: full))
        #expect(fullExport.categories.count == 2)
        #expect(fullExport.tags.count == 1)
        #expect(fullExport.places.first?.importSrc == .mapstr)
        #expect(fullExport.places.first?.createdAt != nil)
    }

    // MARK: - feature flag

    @Test func disabledGuestModeIgnoresTheFile() async throws {
        try await addPlace("Café", paris)
        try await makeService().stash()
        try await wipe()

        let disabled = makeService(isEnabled: false)
        #expect(!disabled.isPending)
        await disabled.restoreLocally()
        await disabled.resolve()
        #expect(try await placeRepo.fetch().isEmpty)
        #expect(disabled.prompt == nil)
        // Left as is
        #expect(makeService().isPending)
    }

    // MARK: - don't add

    @Test func dontAddConfirmCancelAndDiscard() async throws {
        try await addPlace("Café", paris)
        let service = makeService()
        try await service.stash()
        try await wipe()
        try await addPlace("Bakery", rome)
        await service.resolve()
        #expect(service.prompt == .add(count: 1))

        service.askDiscard()
        #expect(service.prompt == .confirmDiscard(count: 1, exported: false))
        service.cancelDiscard()
        #expect(service.prompt == .add(count: 1))

        service.askDiscard()
        service.exportFirst()
        #expect(service.exportURL != nil)
        // Still waiting for an answer while the file is shared
        await service.resolve()
        #expect(service.prompt == .confirmDiscard(count: 1, exported: false))

        service.exportURL = nil
        service.discard()
        #expect(service.prompt == nil)
        #expect(!service.isPending)
        #expect(try await placeRepo.fetch().map(\.name) == ["Bakery"])
    }

    @Test func completedShareSwitchesToExportedWording() async throws {
        try await addPlace("Café", paris)
        let service = makeService()
        try await service.stash()
        try await wipe()
        try await addPlace("Bakery", rome)
        await service.resolve()
        service.askDiscard()

        // Canceled share: nothing changes
        service.exportFirst()
        service.exportFinished(completed: false)
        service.exportURL = nil
        #expect(service.prompt == .confirmDiscard(count: 1, exported: false))

        service.exportFirst()
        service.exportFinished(completed: true)
        service.exportURL = nil
        #expect(service.prompt == .confirmDiscard(count: 1, exported: true))

        // Same file: still exported after a Cancel → Don't add round trip
        service.cancelDiscard()
        #expect(service.prompt == .add(count: 1))
        service.askDiscard()
        #expect(service.prompt == .confirmDiscard(count: 1, exported: true))

        service.discard()
        #expect(!service.isPending)
    }
}
