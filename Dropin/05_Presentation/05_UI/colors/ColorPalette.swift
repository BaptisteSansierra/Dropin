//
//  ColorPalette.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//

import SwiftUI

/// Proposed colors for categories and tags: muted, readable with white text
enum ColorPalette {

    static let brightness: Double = 0.62                          // fixed for readable white text
    static let saturationRange: ClosedRange<Double> = 0.38...0.52
    private static let hueOffsetRange: ClosedRange<Double> = -0.03...0.03

    /// `count` colors in hue order, evenly spaced, with one small random hue offset
    /// (±0.03) shared by all, and a random saturation per color within saturationRange.
    static func swatches(count: Int) -> [Color] {
        guard count > 0 else { return [] }
        let offset = Double.random(in: hueOffsetRange)
        return (0..<count).map { idx in
            var hue = (Double(idx) / Double(count) + offset).truncatingRemainder(dividingBy: 1)
            if hue < 0 { hue += 1 }
            return Color(hue: hue,
                         saturation: .random(in: saturationRange),
                         brightness: brightness)
        }
    }

    /// Default color for a newly created category or tag.
    static func random() -> Color {
        Color(hue: .random(in: 0..<1),
              saturation: .random(in: saturationRange),
              brightness: brightness)
    }
}
