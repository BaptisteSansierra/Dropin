//
//  MockCategoryRepository.swift
//  DropinTests
//
//  Created by baptiste sansierra on 16/10/25.
//

import Foundation
@testable import Dropin

@MainActor
final class MockCategoryRepository: CategoryRepository {
    
    private var categories: [Dropin.Category]
    private(set) var lastUpsertSpaceId: UUID?
    //private var allPlaces: [Place]

//    init(initialCategories: [Category] = [], allPlaces: [Place]) {
//        self.categories = initialCategories
//        self.allPlaces = allPlaces
//    }
    init(initialCategories: [Dropin.Category] = []) {
        self.categories = initialCategories
    }

    func nameExists(_ name: String, excluding id: UUID?) async throws -> Bool {
        categories.contains { $0.isActive && $0.id != id && $0.name.nameKey == name.nameKey }
    }

    func exists(_ place: Dropin.Category) async throws -> Bool {
        if let _ = categories.first(where: { $0.id == place.id }) {
            return true
        }
        return false
    }
    
    func create(_ category: Dropin.Category) async throws {
        categories.append(category)
    }
    
    /*
    func delete(_ category: Dropin.Category) async throws {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else {
            fatalError("shouldn't be reached, protected by UseCase")
        }
        Log.info("Remove category at index \(index)")
        categories.remove(at: index)
    }
     */
    
    func update(_ category: Dropin.Category) async throws {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else {
            throw DataError.notFound(msg: "not found")
        }
        categories[index] = category
    }
    
    func fetch() async throws -> [Dropin.Category] {
        return categories
    }
    
    func fetchWithPlaceCount() async throws -> [(Dropin.Category, Int)] {
        return categories
            .map({ ($0, 0) }) // dummy impl
    }

    func fetch(_ id: UUID) async throws -> Dropin.Category {
        guard let g = categories.first(where: { $0.id == id }) else {
            throw DataError.notFound(msg: "not found")
        }
        return g
    }
    
    func upsert(_ category: Dropin.Category, shouldSave: Bool) async throws {
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        } else {
            categories.append(category)
        }
    }

    func upsert(_ category: Dropin.Category, spaceId: UUID, shouldSave: Bool) async throws {
        lastUpsertSpaceId = spaceId
        try await upsert(category, shouldSave: shouldSave)
    }
    
    func clearTable() async throws {
        categories.removeAll()
    }

    func softDeleteAll(at deletedAt: Date) async throws -> [UUID] {
        var ids: [UUID] = []
        for index in categories.indices where categories[index].isActive {
            categories[index].deletedAt = deletedAt
            categories[index].updatedAt = deletedAt
            ids.append(categories[index].id)
        }
        return ids
    }
}
