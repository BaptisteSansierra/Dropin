//
//  DeleteLibrary.swift
//  Dropin
//
//  Created by baptiste sansierra on 05/5/26.
//

import Foundation

@MainActor
struct DeleteLibrary {
    private let generalRepository: GeneralRepository
    private let spaceRepository: SpaceRepository
    private let placeRepository: PlaceRepository
    private let categoryRepository: CategoryRepository
    private let tagRepository: TagRepository

    init(generalRepository: GeneralRepository,
         spaceRepository: SpaceRepository,
         placeRepository: PlaceRepository,
         categoryRepository: CategoryRepository,
         tagRepository: TagRepository) {
        self.generalRepository = generalRepository
        self.spaceRepository = spaceRepository
        self.placeRepository = placeRepository
        self.categoryRepository = categoryRepository
        self.tagRepository = tagRepository
    }

    func callAsFunction() async throws {
        let deleteAt = Date.now

        // Soft delete everything, in every space, one bulk write per table (each repository saves its own)
        do {
            Log.debug("initiate delete library")
            let tags = try await tagRepository.softDeleteAll(at: deleteAt)
            let categories = try await categoryRepository.softDeleteAll(at: deleteAt)
            let places = try await placeRepository.softDeleteAll(at: deleteAt)
            let spaces = try await spaceRepository.softDeleteAll(at: deleteAt)
            Log.debug(" - tags : \(tags.count)")
            Log.debug(" - categories : \(categories.count)")
            Log.debug(" - places : \(places.count)")
            Log.debug(" - spaces : \(spaces.count)")
        } catch {
            // The failing table isn't saved: drop its pending changes. Tables already saved stay deleted
            let rollbackContext = RollbackContext(repository: generalRepository)
            await rollbackContext()
            throw error
        }
    }
}
