//
//  CountPlaces.swift
//  Dropin
//
//  Created by baptiste sansierra on 18/12/26.
//

import Foundation

@MainActor
struct CountPlaces: Sendable {
    private let repository: PlaceRepository

    init(repository: PlaceRepository) {
        self.repository = repository
    }

    func callAsFunction() async throws -> Int {
        return try await repository.count()
    }
}
