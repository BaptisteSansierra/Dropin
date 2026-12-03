//
//  PaletteSwatchRow.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//

import SwiftUI

/// A single row of color swatches filling the width, the one matching `selection` ringed
struct PaletteSwatchRow: View {

    // MARK: - State & Bindings
    @Binding private var selection: Color
    /// Generated once per presentation: they don't change while the view is open
    @State private var colors: [Color]

    // MARK: - Private properties
    private let onPick: ((Color) -> Void)?
    /// A selection matching no swatch (e.g. from the custom picker) replaces the first one
    private let followsSelection: Bool
    private static let swatchSize: CGFloat = 22
    private static let ringSize: CGFloat = 28
    private static let ringWidth: CGFloat = 2
    /// RGBA tolerance to consider a swatch as the selection
    private static let tolerance: Float = 0.01

    // MARK: - Init
    /// `count` palette colors
    init(count: Int,
         selection: Binding<Color>,
         followsSelection: Bool = false,
         onPick: ((Color) -> Void)? = nil) {
        self.init(colors: ColorPalette.swatches(count: count),
                  selection: selection,
                  followsSelection: followsSelection,
                  onPick: onPick)
    }

    /// Given colors, e.g. the current color followed by palette ones
    init(colors: [Color],
         selection: Binding<Color>,
         followsSelection: Bool = false,
         onPick: ((Color) -> Void)? = nil) {
        self._selection = selection
        self._colors = State(initialValue: colors)
        self.followsSelection = followsSelection
        self.onPick = onPick
    }

    // MARK: - Body
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { idx, color in
                swatch(color, index: idx)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: Self.ringSize)
        .onChange(of: selection) { _, newValue in
            guard followsSelection, !colors.isEmpty,
                  !colors.contains(where: { Self.matches($0, newValue) }) else { return }
            colors[0] = newValue
        }
    }

    // MARK: - Subviews
    private func swatch(_ color: Color, index: Int) -> some View {
        let isSelected = Self.matches(color, selection)
        return Button {
            selection = color
            onPick?(color)
        } label: {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: Self.swatchSize, height: Self.swatchSize)
                if isSelected {
                    Circle()
                        .stroke(.textPrimary, lineWidth: Self.ringWidth)
                        .frame(width: Self.ringSize - Self.ringWidth, height: Self.ringSize - Self.ringWidth)
                }
            }
            .frame(width: Self.ringSize, height: Self.ringSize)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("color_palette.color_\(index + 1)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - private methods
    private static func matches(_ lhs: Color, _ rhs: Color) -> Bool {
        let env = EnvironmentValues()
        let a = lhs.resolve(in: env)
        let b = rhs.resolve(in: env)
        return abs(a.red - b.red) <= tolerance
            && abs(a.green - b.green) <= tolerance
            && abs(a.blue - b.blue) <= tolerance
            && abs(a.opacity - b.opacity) <= tolerance
    }
}

#if DEBUG

#Preview {
    @Previewable @State var selection: Color = .red
    VStack(spacing: 30) {
        PaletteSwatchRow(count: 12, selection: $selection)
        PaletteSwatchRow(count: 6, selection: $selection)
        Circle()
            .fill(selection)
            .frame(width: 60)
    }
    .padding()
    .background(Color.surface1)
}

#endif
