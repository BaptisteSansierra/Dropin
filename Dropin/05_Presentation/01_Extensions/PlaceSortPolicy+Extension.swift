//
//  PlaceSortPolicy+Extension.swift
//  Dropin
//
//  Created by baptiste sansierra on 13/4/26.
//

import Foundation
import CoreLocation

extension PlaceSortPolicy {
    
    @MainActor
    func apply(_ places: [PlaceUIModel], userPosition: CLLocationCoordinate2D?) -> [PlaceUIModel] {
        switch self {
            case .alphabetically:
                return places.sorted { p1, p2 in
                    if p1.name.compare(p2.name) == .orderedSame {
                        return p1.createdAt.compare(p2.createdAt) == .orderedAscending
                    }
                    return p1.name.compare(p2.name) == .orderedAscending
                }
            case .createdAt:
                return places.sorted { p1, p2 in
                    return p1.createdAt.compare(p2.createdAt) == .orderedAscending
                }
            case .distance:
                guard let userPosition else { return PlaceSortPolicy.alphabetically.apply(places, userPosition: nil) }
                let origin = CLLocation(latitude: userPosition.latitude, longitude: userPosition.longitude)
                return places
                    .map { ($0, origin.distance(from: CLLocation(latitude: $0.coordinates.latitude, longitude: $0.coordinates.longitude))) }
                    .sorted { $0.1 < $1.1 }
                    .map(\.0)
        }
    }
}
