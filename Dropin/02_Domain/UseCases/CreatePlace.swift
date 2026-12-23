//
//  CreatePlace.swift
//  Dropin
//
//  Created by baptiste sansierra on 1/10/25.
//

import Foundation
import CoreLocation

@MainActor
struct CreatePlace {
    private let repository: PlaceRepository
    
    init(repository: PlaceRepository) {
        self.repository = repository
    }

    func callAsFunction(_ place: Place, shouldSave: Bool = true) async throws {
        let place = place.trimmingName()
        guard !place.name.isEmpty else {
            throw DomainError.Place.missingName
        }
        if try await repository.exists(place) {
            throw DomainError.Place.alreadyExists
        }
        try await repository.create(place, shouldSave: shouldSave)
    }
}
