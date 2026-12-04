//
//  AddPlaceMenuView.swift
//  Dropin
//
//  Created by baptiste sansierra on 4/12/26.
//

import SwiftUI

/// "Save a new place" popup card, opened from the hero (+) button, with an arrow pointing down to it
struct AddPlaceMenuView: View {

    // MARK: - Constants
    /// Distance from the screen bottom to the arrow tip.
    /// Mirrors the hero button of PlacesView.customTabView: centered in the tab bar, offset by -50, 55pt wide
    static let bottomOffset: CGFloat = DropinApp.ui.mainTabBarHeight / 2 + 50 + 55 / 2 + 6
    private static let arrowSize: CGFloat = 14
    /// The rotated square is centered on the card bottom edge, it overhangs by half its diagonal
    private static let arrowOverhang: CGFloat = arrowSize / 2 * 2.squareRoot()
    private static let iconTileSize: CGFloat = 34
    private static let rowHorizontalPadding: CGFloat = 14
    private static let rowSpacing: CGFloat = 12

    // MARK: - Private properties
    private let showTip: Bool
    private let onSearch: () -> Void
    private let onCurrentLocation: () -> Void
    private let onDropPin: () -> Void

    // MARK: - Init
    init(showTip: Bool,
         onSearch: @escaping () -> Void,
         onCurrentLocation: @escaping () -> Void,
         onDropPin: @escaping () -> Void) {
        self.showTip = showTip
        self.onSearch = onSearch
        self.onCurrentLocation = onCurrentLocation
        self.onDropPin = onDropPin
    }

    // MARK: - Body
    var body: some View {
        ZStack(alignment: .bottom) {
            arrow
                .offset(y: Self.arrowSize / 2)
            card
        }
        .compositingGroup()
        .shadow(color: .textPrimary.opacity(0.15), radius: 16, y: 6)
        .padding(.bottom, Self.arrowOverhang)
    }

    // MARK: - Subviews
    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("common.save_new_place")
                .textCase(.uppercase)
                .textStyle(.caption2, color: .textSecondary)
                .padding(.horizontal, Self.rowHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            row(title: "menu.new_place.adress", systemImage: "magnifyingglass", action: onSearch)
            rowDivider
            row(title: "menu.new_place.current", systemImage: "location.fill", action: onCurrentLocation)
            rowDivider
            row(title: "menu.new_place.drop_pin", systemImage: "mappin.and.ellipse", action: onDropPin)
            if showTip {
                tipView
                    .padding(10)
            } else {
                Spacer()
                    .frame(height: 6)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(.surface1)
                .stroke(.hairline, lineWidth: 1)
        }
    }

    private var arrow: some View {
        Rectangle()
            .fill(.surface1)
            .stroke(.hairline, lineWidth: 1)
            .frame(width: Self.arrowSize, height: Self.arrowSize)
            .rotationEffect(.degrees(45))
    }

    private func row(title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Self.rowSpacing) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.dropinPrimary.opacity(0.12))
                        .frame(width: Self.iconTileSize, height: Self.iconTileSize)
                    Image(systemName: systemImage)
                        .textStyle(.subheadline, color: .dropinPrimary)
                }
                .accessibilityHidden(true)
                Text(title)
                    .textStyle(.body, color: .textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .textStyle(.footnote, color: .textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Self.rowHorizontalPadding)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Inset to align with the row labels
    private var rowDivider: some View {
        Divider()
            .padding(.leading, Self.rowHorizontalPadding + Self.iconTileSize + Self.rowSpacing)
    }

    private var tipView: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.max")
                .textStyle(.subheadline, color: .tipAccent)
                .accessibilityHidden(true)
            Text("add_place_menu.tip")
                .textStyle(.footnote, color: .textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(.backgroundPrimary)
        }
    }
}

#if DEBUG

#Preview {
    ZStack(alignment: .bottom) {
        Color.backgroundSecondary
            .ignoresSafeArea()
        VStack(spacing: 30) {
            AddPlaceMenuView(showTip: false, onSearch: {}, onCurrentLocation: {}, onDropPin: {})
            AddPlaceMenuView(showTip: true, onSearch: {}, onCurrentLocation: {}, onDropPin: {})
        }
        .padding(.horizontal, 24)
    }
}

#endif
