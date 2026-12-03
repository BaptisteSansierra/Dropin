//
//  TagSuggestion.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//
//  Built-in tag suggestions of the tag selector
//

import SwiftUI

struct TagSuggestion: Identifiable {

    let nameKey: String
    let colorHex: String

    var id: String { nameKey }
    var name: String { String(localized: LocalizedStringResource(stringLiteral: nameKey)) }
    var color: Color { Color(rgba: colorHex) }

    static let all: [TagSuggestion] = [
        TagSuggestion(nameKey: "tag_suggestion.to_try", colorHex: "#577C9E"),
        TagSuggestion(nameKey: "tag_suggestion.favorite", colorHex: "#9E5764"),
        TagSuggestion(nameKey: "tag_suggestion.been_there", colorHex: "#90579E"),
        TagSuggestion(nameKey: "tag_suggestion.terrace", colorHex: "#9E7557"),
        TagSuggestion(nameKey: "tag_suggestion.with_kids", colorHex: "#9E9757"),
        TagSuggestion(nameKey: "tag_suggestion.dog_friendly", colorHex: "#579E89"),
        TagSuggestion(nameKey: "tag_suggestion.vegetarian", colorHex: "#659E57"),
        TagSuggestion(nameKey: "tag_suggestion.wifi", colorHex: "#5D579E"),
    ]

    /// The suggestions no existing tag already uses
    static func available(existingNames: [String]) -> [TagSuggestion] {
        let taken = Set(existingNames.map(\.lemmaNormalized))
        return all.filter { !taken.contains($0.name.lemmaNormalized) }
    }
}
