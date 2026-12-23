//
//  ColorPalette.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//

import SwiftUI

/// Proposed colors for categories and tags: muted, readable with white text
enum ColorPalette {

    /// Hue families, centers on the 0...1 hue wheel
    enum HueFamily: CaseIterable {
        case red, orange, yellow, green, teal, blue, purple, pink

        var center: Double {
            switch self {
                case .red:    0.00
                case .orange: 0.08
                case .yellow: 0.14
                case .green:  0.33
                case .teal:   0.50
                case .blue:   0.60
                case .purple: 0.75
                case .pink:   0.90
            }
        }
    }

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

    static func random() -> Color {
        Color(hue: .random(in: 0..<1),
              saturation: .random(in: saturationRange),
              brightness: brightness)
    }

    static func randomString() -> String {
        random().hex
    }

    static func random(around family: HueFamily) -> Color {
        let familySpread: Double = 0.03
        var hue = family.center + .random(in: -familySpread...familySpread)
        hue = hue.truncatingRemainder(dividingBy: 1)
        if hue < 0 { hue += 1 }   // red wraps around 0
        return Color(hue: hue,
                     saturation: .random(in: saturationRange),
                     brightness: brightness)
    }
}
