//
//  TagRepositoryImpl.swift
//  Dropin
//
//  Created by baptiste sansierra on 2/10/25.
//

import Foundation
import SwiftData

public final class TagRepositoryImpl: TagRepository {
    
    private let modelContext: ModelContext
    private let spaceContext: SpaceContext

    init(modelContext: ModelContext, spaceContext: SpaceContext) {
        self.modelContext = modelContext
        self.spaceContext = spaceContext
    }
    
    // MARK: repository protocol methods
    func exists(_ tag: Tag) async throws -> Bool {
        do {
            _ = try await retrieveTag(domainTag: tag)
            return true
        } catch DataError.duplicate(_) {
            return true
        } catch DataError.notFound(_) {
            return false
        }
    }

    func nameExists(_ name: String, excluding id: UUID?) async throws -> Bool {
        let key = name.nameKey
        return try await fetch().contains { $0.isActive && $0.id != id && $0.name.nameKey == key }
    }

    func create(_ tag: Tag, shouldSave: Bool) async throws {
        let sdTag = TagMapper.toData(tag, spaceId: spaceContext.currentSpaceId)
        modelContext.insert(sdTag)
        if shouldSave {
            try modelContext.save()
        }
    }
    
    /* hard delete not used
    func delete(_ tag: Tag) async throws {
        let model = try await retrieveTag(domainTag: tag)
        modelContext.delete(model)
        try modelContext.save()
    }
     */
    
    func update(_ tag: Tag) async throws {
        let model = try await retrieveTag(domainTag: tag)
        model.name = tag.name
        model.color = tag.color
        model.deletedAt = tag.deletedAt
        model.updatedAt = tag.updatedAt
        try modelContext.save()
    }
    
    func fetch() async throws -> [Tag] {
        return try await fetchRecords().map { TagMapper.toDomain($0) }
    }

    #if false
    func fetchWithPlaceCount() async throws -> [(Tag, Int)] {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<TagRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<TagRecord>(predicate: predicate,
                                          sortBy: [SortDescriptor(\TagRecord.name),
                                                   SortDescriptor(\TagRecord.createdAt)])
        let sdTags = try modelContext.fetch(desc)
        return sdTags.map { (TagMapper.toDomain($0),
                             $0.places
                                 .filter { $0.deletedAt == nil }
                                 .count) }
    }
    #endif

    func fetchWithPlaceCount() async throws -> [(Tag, Int)] {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<TagRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<TagRecord>(predicate: predicate,
                                          sortBy: [SortDescriptor(\TagRecord.name),
                                                   SortDescriptor(\TagRecord.createdAt)])
        let sdTags = try modelContext.fetch(desc)
        // One pass over the active places (tag links prefetched) instead of one count query per tag
        var counts: [UUID: Int] = [:]
        var placeDesc = FetchDescriptor<PlaceRecord>(predicate: #Predicate { $0.deletedAt == nil && $0.spaceId == spaceId })
        placeDesc.relationshipKeyPathsForPrefetching = [\.tags]
        for place in try modelContext.fetch(placeDesc) {
            for tag in place.tags {
                counts[tag.identifier, default: 0] += 1
            }
        }
        return sdTags.map { (TagMapper.toDomain($0), counts[$0.identifier] ?? 0) }
    }
    
    func fetch(_ id: UUID) async throws -> Tag {
        let sdTag = try await retrieveTag(tagId: id)
        return TagMapper.toDomain(sdTag)
    }
    
    func upsert(_ tag: Tag, shouldSave: Bool) async throws {
        try await upsert(tag, spaceId: spaceContext.currentSpaceId, shouldSave: shouldSave)
    }

    /// `spaceId` is only used for the insert branch; an existing record keeps its own
    /// spaceId untouched, so an upsert can never silently reassign an entity's space.
    func upsert(_ tag: Tag, spaceId: UUID, shouldSave: Bool) async throws {
        let tagId = tag.id
        // Looked up by id alone, across all spaces: SyncService.pull must be able to find and
        // update an existing local record regardless of which space is currently active.
        let descriptor = FetchDescriptor<TagRecord>(predicate: #Predicate { $0.identifier == tagId })
        if let existing = try modelContext.fetch(descriptor).first {
            // Update
            existing.name      = tag.name
            existing.color     = tag.color
            existing.updatedAt = tag.updatedAt
            existing.deletedAt = tag.deletedAt
        } else if tag.deletedAt == nil {
            // Insert
            let sdTag = TagMapper.toData(tag, spaceId: spaceId)
            modelContext.insert(sdTag)
        } else {
            // Tombstone for a tag we never had locally — nothing to do.
            return
        }
        if shouldSave {
            try modelContext.save()
        }
    }
    
    func upsert(_ tags: [Tag], shouldSave: Bool) async throws {
        // By id across all spaces, same as the single upsert (SyncService.pull)
        // Duplicated identifiers keep the first record instead of crashing
        var existing = Dictionary(try await fetchAllRecords().map({ ($0.identifier, $0) }),
                                  uniquingKeysWith: { first, _ in first })
        for tag in tags {
            if let record = existing[tag.id] {
                // Already deleted on both sides: nothing to change
                if record.deletedAt != nil && tag.deletedAt != nil { continue }
                // Update
                record.name      = tag.name
                record.color     = tag.color
                record.updatedAt = tag.updatedAt
                record.deletedAt = tag.deletedAt
            } else if tag.deletedAt == nil {
                // Insert, in its own space when known (pulled), the current one otherwise
                let sdTag = TagMapper.toData(tag, spaceId: tag.spaceId ?? spaceContext.currentSpaceId)
                modelContext.insert(sdTag)
                // The same id twice in `tags`: the second one updates this record
                existing[tag.id] = sdTag
            } else {
                // Tombstone for a tag we never had locally: nothing to do.
                continue
            }
        }
        if shouldSave {
            try modelContext.save()
        }
    }

    func clearTable() async throws {
        try modelContext.delete(model: TagRecord.self)
        try modelContext.save()
    }
    
    func softDeleteAll(at deletedAt: Date) async throws -> [UUID] {
        // Every space. Already deleted ones are left as is: not stamped nor pushed again
        let tags = try await fetchAllRecords().filter { $0.deletedAt == nil }
        var ids: [UUID] = []
        for tag in tags {
            tag.deletedAt = deletedAt
            tag.updatedAt = deletedAt
            ids.append(tag.identifier)
        }
        try modelContext.save()
        return ids
    }

    // MARK: private methods
    private func fetchAllRecords() async throws -> [TagRecord] {
        // Every space, soft deleted ones included
        try modelContext.fetch(FetchDescriptor<TagRecord>())
    }

    func fetchRecords() async throws -> [TagRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<TagRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<TagRecord>(predicate: predicate,
                                          sortBy: [SortDescriptor(\TagRecord.name),
                                                   SortDescriptor(\TagRecord.createdAt)])
        return try modelContext.fetch(desc)
    }

    private func retrieveTag(domainTag: Tag) async throws -> TagRecord {
        let tagId = domainTag.id
        return try await retrieveTag(tagId: tagId)
    }

    private func retrieveTag(tagId: UUID) async throws -> TagRecord {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<TagRecord> { $0.identifier == tagId && $0.spaceId == spaceId }
        let descriptor = FetchDescriptor<TagRecord>(predicate: predicate)
        let sdTags = try modelContext.fetch(descriptor)
        guard let result = sdTags.first else {
            throw DataError.notFound(msg: "couldn't find TagRecord with id \(tagId)")
        }
        guard sdTags.count < 2 else {
            throw DataError.duplicate(msg: "found \(sdTags.count) TagRecords with id \(tagId)")
        }
        return result
    }
}
