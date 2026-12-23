//
//  PlaceRepositoryImpl.swift
//  Dropin
//
//  Created by baptiste sansierra on 1/10/25.
//

import Foundation
import SwiftData

public final class PlaceRepositoryImpl: PlaceRepository {
    private let modelContext: ModelContext
    private let spaceContext: SpaceContext

    init(modelContext: ModelContext, spaceContext: SpaceContext) {
        self.modelContext = modelContext
        self.spaceContext = spaceContext
    }
    
    // MARK: repository protocol methods
    func exists(_ place: Place) async throws -> Bool {
        do {
            _ = try await retrievePlace(domainPlace: place)
            return true
        } catch DataError.duplicate(_) {
            return true
        } catch DataError.notFound(_) {
            return false
        }
    }

    func create(_ places: [Place]) async throws {
        let placeTuples = places.map({ (record: PlaceMapper.toData($0, spaceId: spaceContext.currentSpaceId), domain: $0) })
        
        // Duplicated identifiers (nothing makes them unique in the schema) keep the first record instead of crashing
        let sdCategories = Dictionary(try await fetchCategoryRecords().map({ ($0.identifier, $0) }), uniquingKeysWith: { first, _ in first })
        let sdTags = Dictionary(try await fetchTagRecords().map({ ($0.identifier, $0) }), uniquingKeysWith: { first, _ in first })
        
        for placeTuple in placeTuples {
            // Insert before wiring relationships: assigning sdPlace.tags/category while it's
            // still untracked by any ModelContext is unsafe.
            modelContext.insert(placeTuple.record)

            // Link to category
            if let domainCategory = placeTuple.domain.category {
                if let sdCategory = sdCategories[domainCategory.id] {
                    placeTuple.record.category = sdCategory
                } else {
                    Log.error("couldn't find category \(domainCategory.name) for place \(placeTuple.record.name)")
                }
            }
            
            // Link to tags
            let tagIds = placeTuple.domain.tags.map { $0.id }
            placeTuple.record.tags = tagIds.compactMap({ sdTags[$0] })
        }
        try modelContext.save()
    }

    func create(_ place: Place, shouldSave: Bool) async throws {
        let sdPlace = PlaceMapper.toData(place, spaceId: spaceContext.currentSpaceId)
        // Insert before wiring relationships: assigning sdPlace.tags/category while it's
        // still untracked by any ModelContext is unsafe.
        modelContext.insert(sdPlace)
        try await linkTags(sdPlace: sdPlace, domainPlace: place)
        try await linkCategory(sdPlace: sdPlace, domainPlace: place)
        if shouldSave {
            try modelContext.save()
        }
    }
    
    /* hard delete not used
    func delete(_ place: Place) async throws {
        let model = try await retrievePlace(domainPlace: place)
        modelContext.delete(model)
        try modelContext.save()
    }
     */

    func fetch(_ id: UUID) async throws -> Place {
        let sdPlace = try await retrievePlace(uuid: id)
        return PlaceMapper.toDomain(sdPlace)
    }

    func fetch() async throws -> [Place] {
        return try await fetch(nil)
    }
    
    func fetch(_ filter: PlaceFilter?) async throws -> [Place] {
        let domainPlaces = try await fetchRecords().map { PlaceMapper.toDomain($0) }
        if let filter = filter, filter.isActive {
            return domainPlaces.filter { place in
                filter.matches(place)
            }
        } else {
            return domainPlaces
        }
    }

    func fetch(categoryId: UUID) async throws -> [Place] {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<PlaceRecord> { $0.spaceId == spaceId && /*$0.deletedAt == nil &&*/ $0.category?.identifier == categoryId }
        let sorts: [SortDescriptor<PlaceRecord>] = [SortDescriptor<PlaceRecord>(\.createdAt), SortDescriptor<PlaceRecord>(\.name)]
        let descriptor = FetchDescriptor<PlaceRecord>(predicate: predicate, sortBy: sorts)
        let sdPlaces = try modelContext.fetch(descriptor)
        let domainPlaces = sdPlaces.map { PlaceMapper.toDomain($0) }
        return domainPlaces
    }

    func fetch(tagId: UUID) async throws -> [Place] {
        let spaceId = spaceContext.currentSpaceId
        let sorts: [SortDescriptor<PlaceRecord>] = [SortDescriptor<PlaceRecord>(\.createdAt), SortDescriptor<PlaceRecord>(\.name)]
        let descriptor = FetchDescriptor<PlaceRecord>(
            predicate: #Predicate { place in
                place.spaceId == spaceId && /*place.deletedAt == nil &&*/ place.tags.contains { $0.identifier == tagId }
            }, sortBy: sorts
        )
        let sdPlaces = try modelContext.fetch(descriptor)
        let domainPlaces = sdPlaces.map { PlaceMapper.toDomain($0) }
        return domainPlaces
    }
    
    func update(_ place: Place) async throws {
        let sdPlace = try await retrievePlace(domainPlace: place)
        sdPlace.name = place.name
        sdPlace.latitude = place.coordinates.latitude
        sdPlace.longitude = place.coordinates.longitude
        sdPlace.address = place.address
        sdPlace.address2 = place.address2
        sdPlace.icon = place.icon
        sdPlace.rating = place.rating
        sdPlace.phone = place.phone
        sdPlace.email = place.email
        sdPlace.url = place.url
        sdPlace.notes = place.notes
        sdPlace.updatedAt = place.updatedAt
        try await linkTags(sdPlace: sdPlace, domainPlace: place)
        try await linkCategory(sdPlace: sdPlace, domainPlace: place)
        sdPlace.deletedAt = place.deletedAt
        try modelContext.save()
    }

    func upsert(_ place: Place, shouldSave: Bool) async throws {
        try await upsert(place, spaceId: spaceContext.currentSpaceId, shouldSave: shouldSave)
    }

    /// `spaceId` is only used for the insert branch; an existing record keeps its own
    /// spaceId untouched, so an upsert can never silently reassign an entity's space.
    func upsert(_ place: Place, spaceId: UUID, shouldSave: Bool) async throws {
        let placeId = place.id
        // Looked up by id alone, across all spaces: SyncService.pull must be able to find and
        // update an existing local record regardless of which space is currently active.
        let predicate = #Predicate<PlaceRecord> { $0.identifier == placeId }
        let descriptor = FetchDescriptor<PlaceRecord>(predicate: predicate)
        if let existing = try modelContext.fetch(descriptor).first {
            // Update
            existing.name = place.name
            existing.latitude = place.coordinates.latitude
            existing.longitude = place.coordinates.longitude
            existing.address = place.address
            existing.address2 = place.address2
            existing.icon = place.icon
            existing.rating = place.rating
            existing.phone = place.phone
            existing.email = place.email
            existing.url = place.url
            existing.notes = place.notes
            existing.updatedAt = place.updatedAt
            try await linkTags(sdPlace: existing, domainPlace: place)
            try await linkCategory(sdPlace: existing, domainPlace: place)
            existing.deletedAt = place.deletedAt
        } else if place.deletedAt == nil {
            // Insert: tracked by the context before relationships are wired, same reason as create(_:).
            let sdPlace = PlaceMapper.toData(place, spaceId: spaceId)
            modelContext.insert(sdPlace)
            try await linkTags(sdPlace: sdPlace, domainPlace: place)
            try await linkCategory(sdPlace: sdPlace, domainPlace: place)
        } else {
            // Tombstone for a place we never had locally; nothing to do.
            return
        }
        if shouldSave {
            try modelContext.save()
        }
    }

    func upsert(_ places: [Place], shouldSave: Bool) async throws {
        // By id across all spaces, same as the single upsert (SyncService.pull)
        // Duplicated identifiers keep the first record instead of crashing
        var existing = Dictionary(try await fetchAllRecords().map({ ($0.identifier, $0) }),
                                  uniquingKeysWith: { first, _ in first })
        // Tags / categories fetched once, in the current space as linkTags / linkCategory
        let sdTags = Dictionary(try await fetchTagRecords().map({ ($0.identifier, $0) }), uniquingKeysWith: { first, _ in first })
        let sdCategories = Dictionary(try await fetchCategoryRecords().map({ ($0.identifier, $0) }), uniquingKeysWith: { first, _ in first })
        for place in places {
            if let record = existing[place.id] {
                // Already deleted on both sides: nothing to change
                if record.deletedAt != nil && place.deletedAt != nil { continue }
                // Update
                record.name = place.name
                record.latitude = place.coordinates.latitude
                record.longitude = place.coordinates.longitude
                record.address = place.address
                record.address2 = place.address2
                record.icon = place.icon
                record.rating = place.rating
                record.phone = place.phone
                record.email = place.email
                record.url = place.url
                record.notes = place.notes
                record.updatedAt = place.updatedAt
                link(record, to: place, tags: sdTags, categories: sdCategories)
                record.deletedAt = place.deletedAt
            } else if place.deletedAt == nil {
                // Insert, in its own space when known (pulled), the current one otherwise.
                // Tracked by the context before relationships are wired, same reason as create(_:)
                let sdPlace = PlaceMapper.toData(place, spaceId: place.spaceId ?? spaceContext.currentSpaceId)
                modelContext.insert(sdPlace)
                link(sdPlace, to: place, tags: sdTags, categories: sdCategories)
                // The same id twice in `places`: the second one updates this record
                existing[place.id] = sdPlace
            } else {
                // Tombstone for a place we never had locally: nothing to do.
                continue
            }
        }
        if shouldSave {
            try modelContext.save()
        }
    }

    func count() async throws -> Int {
        // Counted by SQLite: no record loaded
        let spaceId = spaceContext.currentSpaceId
        return try modelContext.fetchCount(FetchDescriptor<PlaceRecord>(
            predicate: #Predicate { $0.spaceId == spaceId && $0.deletedAt == nil }))
    }

    func clearTable() async throws {
        // Batch delete is more efficient but has a limitation, it can't honor relationship rules, may be fixed at some point ?...
        // try modelContext.delete(model: PlaceRecord.self)

        let all = try modelContext.fetch(FetchDescriptor<PlaceRecord>())
        for item in all { modelContext.delete(item) }
        try modelContext.save()
    }
    
    func softDeleteAll(at deletedAt: Date) async throws -> [UUID] {
        // Every space. Already deleted ones are left as is: not stamped nor pushed again
        let items = try await fetchAllRecords().filter { $0.deletedAt == nil }
        var ids: [UUID] = []
        for item in items {
            item.deletedAt = deletedAt
            item.updatedAt = deletedAt
            ids.append(item.identifier)
        }
        try modelContext.save()
        return ids
    }

    // MARK: private methods
    private func fetchAllRecords() async throws -> [PlaceRecord] {
        // Every space, soft deleted ones included
        try modelContext.fetch(FetchDescriptor<PlaceRecord>())
    }

    /// linkTags / linkCategory from records fetched once: no fetch per place.
    /// Tags / category not found are dropped (deleted, tombstone skipped), only actual changes are written
    private func link(_ sdPlace: PlaceRecord, to place: Place,
                      tags sdTags: [UUID: TagRecord], categories sdCategories: [UUID: CategoryRecord]) {
        let tags = Set(place.tags.map(\.id)).compactMap { sdTags[$0] }
        if tags.count < place.tags.count {
            Log.debug("link: place \(sdPlace.name) references \(place.tags.count - tags.count) tag(s) no longer available locally — dropping")
        }
        if Set(sdPlace.tags.map(\.identifier)) != Set(tags.map(\.identifier)) {
            sdPlace.tags = tags
        }
        let category = place.category.flatMap { sdCategories[$0.id] }
        if sdPlace.category?.identifier != category?.identifier {
            sdPlace.category = category
        }
    }

    private func fetchRecords() async throws -> [PlaceRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<PlaceRecord> { $0.spaceId == spaceId }
        let sorts: [SortDescriptor<PlaceRecord>] = [SortDescriptor<PlaceRecord>(\.createdAt), SortDescriptor<PlaceRecord>(\.name)]
        let descriptor = FetchDescriptor<PlaceRecord>(predicate: predicate, sortBy: sorts)
        return try modelContext.fetch(descriptor)
    }
    
    private func fetchTagRecords() async throws -> [TagRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<TagRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<TagRecord>(predicate: predicate)
        return try modelContext.fetch(desc)
    }

    private func fetchCategoryRecords() async throws -> [CategoryRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<CategoryRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<CategoryRecord>(predicate: predicate)
        return try modelContext.fetch(desc)
    }

    private func retrievePlace(domainPlace: Place) async throws -> PlaceRecord {
        return try await retrievePlace(uuid: domainPlace.id)
    }
    
    private func retrievePlace(uuid: UUID) async throws -> PlaceRecord {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<PlaceRecord> { $0.identifier == uuid && $0.spaceId == spaceId }
        let descriptor = FetchDescriptor<PlaceRecord>(predicate: predicate)
        let sdPlaces = try modelContext.fetch(descriptor)
        guard let result = sdPlaces.first else {
            throw DataError.notFound(msg: "couldn't find PlaceRecord with id \(uuid)")
        }
        guard sdPlaces.count < 2 else {
            throw DataError.duplicate(msg: "found \(sdPlaces.count) SDPlaces with id \(uuid)")
        }
        return result
    }
    
    private func linkTags(sdPlace: PlaceRecord, domainPlace: Place) async throws {
        // Relationship writes are costly (inverse update, observation), only write actual changes
        guard domainPlace.tags.count > 0 else {
            if !sdPlace.tags.isEmpty { sdPlace.tags = [] }
            return
        }
        let tagIdentifiers = Set(domainPlace.tags.map { $0.id }) // Ensure no duplicates
        let spaceId = spaceContext.currentSpaceId
        let tagPredicate = #Predicate<TagRecord> { tagIdentifiers.contains($0.identifier) && $0.spaceId == spaceId }
        let tagDescriptor = FetchDescriptor<TagRecord>(predicate: tagPredicate)
        let sdTags = try modelContext.fetch(tagDescriptor)

        // A referenced tag that isn't found locally means it's been deleted —
        // TagRepositoryImpl.upsert intentionally skips materializing a tombstone
        // for a tag we never had locally. Drop the dangling reference rather
        // than failing the whole place over it.
        if sdTags.count < tagIdentifiers.count {
            Log.debug("linkTags: place \(sdPlace.name) references \(tagIdentifiers.count - sdTags.count) tag(s) no longer available locally — dropping")
        }
        if sdTags.count > tagIdentifiers.count {
            throw DataError.duplicate(msg: "found \(sdTags.count) TagRecords when looking for \(tagIdentifiers.count) ids : \(tagIdentifiers)")
        }
        if Set(sdPlace.tags.map(\.identifier)) != Set(sdTags.map(\.identifier)) {
            sdPlace.tags = sdTags
        }
    }
    
    private func linkCategory(sdPlace: PlaceRecord, domainPlace: Place) async throws {
        // Same as linkTags, only write actual changes
        guard let category = domainPlace.category else {
            if sdPlace.category != nil { sdPlace.category = nil }
            return
        }
        let categoryId = category.id
        let spaceId = spaceContext.currentSpaceId
        let categoryPredicate = #Predicate<CategoryRecord> { $0.identifier == categoryId && $0.spaceId == spaceId }
        let categoryDescriptor = FetchDescriptor<CategoryRecord>(predicate: categoryPredicate)
        let sdCategories = try modelContext.fetch(categoryDescriptor)
        guard let sdCategory = sdCategories.first else {
            // Same as linkTags: a referenced category that no longer exists
            // locally (deleted, tombstone skipped) shouldn't fail the whole
            // place — just drop the dangling reference.
            Log.debug("linkCategory: place \(sdPlace.name) references category \(category.id) no longer available locally — dropping")
            if sdPlace.category != nil { sdPlace.category = nil }
            return
        }
        guard sdCategories.count < 2 else {
            throw DataError.duplicate(msg: "found \(sdCategories.count) CategoryRecords with id \(category.id)")
        }
        if sdPlace.category?.identifier != sdCategory.identifier {
            sdPlace.category = sdCategory
        }
    }
}

