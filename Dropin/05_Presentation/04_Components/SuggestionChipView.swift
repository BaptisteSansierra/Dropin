//
//  SuggestionChipView.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//

import SwiftUI

/// A category or tag suggestion: dashed capsule in the suggestion's color, "+" and name
struct SuggestionChipView: View {

    let name: String
    let color: Color

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "plus")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 10)
                .padding(.trailing, 6)
            Text(name)
                .textStyle(.tagSticker, color: .textPrimary)
        }
        .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
        .background {
            Capsule()
                .stroke(color, style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
        }
        .contentShape(Capsule())
    }
}

#if DEBUG

#Preview {
    FlowLayout(alignment: .leading) {
        ForEach(TagSuggestion.all) { suggestion in
            SuggestionChipView(name: suggestion.name, color: suggestion.color)
        }
        ForEach(CategorySuggestion.all) { suggestion in
            SuggestionChipView(name: suggestion.name, color: suggestion.color)
        }
    }
    .padding()
    .background(Color.backgroundPrimary)
}

#endif
