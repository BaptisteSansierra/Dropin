//
//  CategorySuggestion.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//
//  Built-in category suggestions of the category selector. Name and icon come from the
//  MKPointOfInterestCategory mapping, so this lives here (not Domain, MapKit isn't allowed there).
//

import MapKit
import SwiftUI

struct CategorySuggestion: Identifiable {

    let poiCategory: MKPointOfInterestCategory
    /// Apple's tint, hue shifted where two would look alike
    let colorHex: String

    var id: String { poiCategory.rawValue }
    var name: String { poiCategory.displayName }
    var icon: Icon { poiCategory.icon }
    var color: Color { Color(rgba: colorHex) }

    static let all: [CategorySuggestion] = [
        CategorySuggestion(poiCategory: .restaurant, colorHex: "#FF961D"),
        CategorySuggestion(poiCategory: .cafe, colorHex: "#FF611D"),
        CategorySuggestion(poiCategory: .nightlife, colorHex: "#FF6FEA"),
        CategorySuggestion(poiCategory: .store, colorHex: "#FFC400"),
        CategorySuggestion(poiCategory: .park, colorHex: "#20B803"),
        CategorySuggestion(poiCategory: .museum, colorHex: "#FF6FAE"),
        CategorySuggestion(poiCategory: .hotel, colorHex: "#AE6DFF"),
        CategorySuggestion(poiCategory: .landmark, colorHex: "#6E79FF"),
    ]

    /// The suggestions no existing category already uses (e.g. "Museums" hides "Museum")
    static func available(existingNames: [String]) -> [CategorySuggestion] {
        let taken = Set(existingNames.map(\.lemmaNormalized))
        return all.filter { !taken.contains($0.name.lemmaNormalized) }
    }
}
