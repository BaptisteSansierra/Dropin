//
//  CategoryTagInfoCard.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/12/26.
//

import SwiftUI

enum CategoryTagInfoFocus {
    case category
    case tag
}

/// Explains categories vs tags, on top of the category and tag lists
struct CategoryTagInfoCard: View {

    // MARK: - Constants
    static let collapsedKey = "categoryTagInfoCollapsed"
    /// Below this item count the card starts expanded, unless the user closed it
    private static let expandedBelowCount = 4
    private static let unfocusedOpacity: CGFloat = 0.7
    private static let labelWidth: CGFloat = 75

    // Example colors, local to this card
    private static let cafeColor = Color(rgba: "#9C7B9E")
    private static let toTryColor = Color(rgba: "#6F92C4")
    private static let terraceColor = Color(rgba: "#C08A3E")
    private static let wifiColor = Color(rgba: "#6E9E6B")

    // MARK: - State
    /// Closed by the user, shared by both lists
    @AppStorage(CategoryTagInfoCard.collapsedKey) private var collapsed = false
    @State private var expanded: Bool

    // MARK: - private properties
    private let focus: CategoryTagInfoFocus

    // MARK: - init
    /// `itemCount`: the list's item count once loaded, it decides the initial state
    init(focus: CategoryTagInfoFocus, itemCount: Int) {
        self.focus = focus
        let closed = UserDefaults.standard.bool(forKey: Self.collapsedKey)
        _expanded = State(initialValue: itemCount < Self.expandedBelowCount && !closed)
    }

    // MARK: - Body
    var body: some View {
        Group {
            if expanded {
                expandedView
            } else {
                collapsedView
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(.surface1)
                .stroke(.hairline, lineWidth: 1)
        }
    }

    // MARK: - Subviews
    private var expandedView: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch focus {
                case .category:
                    categorySection
                    tagSection
                        .opacity(Self.unfocusedOpacity)
                case .tag:
                    tagSection
                    categorySection
                        .opacity(Self.unfocusedOpacity)
            }
            Divider()
            exampleView
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            closeButton
                .padding(8)
        }
    }

    private var collapsedView: some View {
        Button {
            setExpanded(true)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                Text("category_tag_info.collapsed")
                Spacer()
                Image(systemName: "chevron.down")
            }
            .textStyle(.footnoteMedium, color: .dropinPrimary)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var closeButton: some View {
        Button {
            setExpanded(false)
        } label: {
            ZStack {
                Circle()
                    .fill(.surface2)
                    .stroke(.hairline)
                    .frame(width: 24, height: 24)
                Image(systemName: "xmark")
                    .textStyle(.caption2, color: .textSecondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("common.close"))
    }

    private var categorySection: some View {
        section(title: "category_tag_info.category.title",
                body: "category_tag_info.category.body")
    }

    private var tagSection: some View {
        section(title: "category_tag_info.tag.title",
                body: "category_tag_info.tag.body")
    }

    private func section(title: LocalizedStringKey, body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .textStyle(.footnoteSemibold, color: .textPrimary)
                // Leaves room for the close button
                .padding(.trailing, 24)
            Text(body)
                .textStyle(.caption, color: .textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var exampleView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("category_tag_info.example")
                .textStyle(.footnoteSemibold, color: .textPrimary)
            HStack(spacing: 0) {
                exampleLabel("category_tag_info.example.category_label")
                CategoryView(name: String(localized: "category_tag_info.example.cafe"),
                             color: Self.cafeColor,
                             icon: .sf("cup.and.saucer"),
                             style: .small)
                Spacer(minLength: 0)
            }
            HStack(spacing: 0) {
                exampleLabel("category_tag_info.example.tags_label")
                FlowLayout(alignment: .leading) {
                    TagView(name: String(localized: "category_tag_info.example.to_try"), color: Self.toTryColor)
                    TagView(name: String(localized: "category_tag_info.example.terrace"), color: Self.terraceColor)
                    TagView(name: String(localized: "category_tag_info.example.wifi"), color: Self.wifiColor)
                }
            }
        }
    }

    private func exampleLabel(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .textCase(.uppercase)
            .textStyle(.caption2, color: .textSecondary)
            .frame(width: Self.labelWidth, alignment: .leading)
    }

    // MARK: - Actions
    private func setExpanded(_ value: Bool) {
        withAnimation(.easeInOut(duration: 0.25)) {
            expanded = value
        }
        collapsed = !value
    }
}

#if DEBUG

#Preview {
    ScrollView {
        VStack(spacing: 20) {
            CategoryTagInfoCard(focus: .category, itemCount: 0)
            CategoryTagInfoCard(focus: .tag, itemCount: 0)
            CategoryTagInfoCard(focus: .tag, itemCount: 10)
        }
        .padding()
    }
    .background(Color.backgroundPrimary)
}

#endif
