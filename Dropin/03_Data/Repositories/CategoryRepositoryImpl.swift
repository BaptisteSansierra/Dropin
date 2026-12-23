//
//  CategoryRepositoryImpl.swift
//  Dropin
//
//  Created by baptiste sansierra on 2/10/25.
//

import Foundation
import SwiftData

public final class CategoryRepositoryImpl: CategoryRepository {
    
    private let modelContext: ModelContext
    private let spaceContext: SpaceContext

    init(modelContext: ModelContext, spaceContext: SpaceContext) {
        self.modelContext = modelContext
        self.spaceContext = spaceContext
    }
    
    // MARK: repository protocol methods
    func exists(_ category: Category) async throws -> Bool {
        do {
            _ = try await retrieveCategory(domainCategory: category)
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

    func create(_ category: Category, shouldSave: Bool) async throws {
        let sdCategory = CategoryMapper.toData(category, spaceId: spaceContext.currentSpaceId)
        modelContext.insert(sdCategory)
        if shouldSave {
            try modelContext.save()
        }
    }
    
    /* hard delete not used
    func delete(_ category: Category) async throws {
        let model = try await retrieveCategory(domainCategory: category)
        modelContext.delete(model)
        try modelContext.save()
    }
     */
    
    func update(_ category: Category) async throws {
        let model = try await retrieveCategory(domainCategory: category)
        model.name = category.name
        model.icon = category.icon
        model.color = category.color
        model.deletedAt = category.deletedAt
        model.updatedAt = category.updatedAt
        try modelContext.save()
    }

    func fetch() async throws -> [Category] {
        return try await fetchRecordsInCurrentSpace().map { CategoryMapper.toDomain($0) }
    }

    #if false
    func fetchWithPlaceCount() async throws -> [(Category, Int)] {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<CategoryRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<CategoryRecord>(predicate: predicate,
                                            sortBy: [SortDescriptor(\CategoryRecord.name),
                                                     SortDescriptor(\CategoryRecord.createdAt)])
        let sdCategories = try modelContext.fetch(desc)
        return sdCategories.map { (CategoryMapper.toDomain($0),
                                   $0.places
                                       .filter { $0.deletedAt == nil }
                                       .count) }
    }
    #endif
    
    func fetchWithPlaceCount() async throws -> [(Category, Int)] {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<CategoryRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<CategoryRecord>(predicate: predicate,
                                                   sortBy: [SortDescriptor(\CategoryRecord.name),
                                                            SortDescriptor(\CategoryRecord.createdAt)])
        let sdCategories = try modelContext.fetch(desc)
        // Counted by SQLite (fetchCount): reading tag.places would load every place record
        return try sdCategories.map { sdCategory in
            // A deleted tag isn't shown: no count query
            guard sdCategory.deletedAt == nil else { return (CategoryMapper.toDomain(sdCategory), 0) }
            let categoryId = sdCategory.identifier
            let cPredicate = #Predicate<PlaceRecord> { $0.deletedAt == nil && $0.category?.identifier == categoryId }
            let count = try modelContext.fetchCount(FetchDescriptor<PlaceRecord>(predicate: cPredicate))
            return (CategoryMapper.toDomain(sdCategory), count)
        }
    }

    func fetch(_ id: UUID) async throws -> Category {
        let sdCategory = try await retrieveCategory(categoryId: id)
        return CategoryMapper.toDomain(sdCategory)
    }
    
    func upsert(_ category: Category, shouldSave: Bool) async throws {
        try await upsert(category, spaceId: spaceContext.currentSpaceId, shouldSave: shouldSave)
    }

    /// `spaceId` is only used for the insert branch; an existing record keeps its own
    /// spaceId untouched, so an upsert can never silently reassign an entity's space.
    func upsert(_ category: Category, spaceId: UUID, shouldSave: Bool) async throws {
        let categoryId = category.id
        // Looked up by id alone, across all spaces: SyncService.pull must be able to find and
        // update an existing local record regardless of which space is currently active.
        let descriptor = FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.identifier == categoryId })
        if let existing = try modelContext.fetch(descriptor).first {
            // Update
            existing.name      = category.name
            existing.color     = category.color
            existing.icon      = category.icon
            existing.updatedAt = category.updatedAt
            existing.deletedAt = category.deletedAt
        } else if category.deletedAt == nil {
            // Insert
            let sdCategory = CategoryMapper.toData(category, spaceId: spaceId)
            modelContext.insert(sdCategory)
        } else {
            // Tombstone for a category we never had locally: nothing to do.
            return
        }
        if shouldSave {
            try modelContext.save()
        }
    }

    func upsert(_ categories: [Category], shouldSave: Bool) async throws {
        // By id across all spaces, same as the single upsert (SyncService.pull)
        // Duplicated identifiers keep the first record instead of crashing
        var existing = Dictionary(try await fetchAllRecords().map({ ($0.identifier, $0) }),
                                  uniquingKeysWith: { first, _ in first })
        for category in categories {
            if let record = existing[category.id] {
                // Already deleted on both sides: nothing to change
                if record.deletedAt != nil && category.deletedAt != nil { continue }
                // Update
                record.name      = category.name
                record.color     = category.color
                record.icon      = category.icon
                record.updatedAt = category.updatedAt
                record.deletedAt = category.deletedAt
            } else if category.deletedAt == nil {
                // Insert, in its own space when known (pulled), the current one otherwise
                let sdCategory = CategoryMapper.toData(category, spaceId: category.spaceId ?? spaceContext.currentSpaceId)
                modelContext.insert(sdCategory)
                // The same id twice in `categories`: the second one updates this record
                existing[category.id] = sdCategory
            } else {
                // Tombstone for a category we never had locally: nothing to do.
                continue
            }
        }
        if shouldSave {
            try modelContext.save()
        }
    }
    
    func clearTable() async throws {
        try modelContext.delete(model: CategoryRecord.self)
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
    private func fetchRecords(spaceId: UUID) async throws -> [CategoryRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let predicate = #Predicate<CategoryRecord> { $0.spaceId == spaceId }
        let desc = FetchDescriptor<CategoryRecord>(predicate: predicate,
                                            sortBy: [SortDescriptor(\CategoryRecord.name),
                                                     SortDescriptor(\CategoryRecord.createdAt)])
        return try modelContext.fetch(desc)
    }

    private func fetchAllRecords() async throws -> [CategoryRecord] {
        // Fetching do not ignore soft deleted objects (deletedAt) as swift UI may still rely on one of them
        let desc = FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\CategoryRecord.name),
                                                            SortDescriptor(\CategoryRecord.createdAt)])
        return try modelContext.fetch(desc)
    }

    private func fetchRecordsInCurrentSpace() async throws -> [CategoryRecord] {
        try await fetchRecords(spaceId: spaceContext.currentSpaceId)
    }

    private func retrieveCategory(domainCategory: Category) async throws -> CategoryRecord {
        let categoryId = domainCategory.id
        return try await retrieveCategory(categoryId: categoryId)
    }
    
    private func retrieveCategory(categoryId: UUID) async throws -> CategoryRecord {
        let spaceId = spaceContext.currentSpaceId
        let predicate = #Predicate<CategoryRecord> { $0.identifier == categoryId && $0.spaceId == spaceId }
        let descriptor = FetchDescriptor<CategoryRecord>(predicate: predicate)
        let sdCategories = try modelContext.fetch(descriptor)
        guard let result = sdCategories.first else {
            throw DataError.notFound(msg: "couldn't find CategoryRecord with id \(categoryId)")
        }
        guard sdCategories.count < 2 else {
            throw DataError.duplicate(msg: "found \(sdCategories.count) CategoryRecords with id \(categoryId)")
        }
        return result
    }
}
