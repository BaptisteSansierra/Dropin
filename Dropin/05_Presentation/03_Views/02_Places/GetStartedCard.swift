//
//  GetStartedCard.swift
//  Dropin
//
//  Created by baptiste sansierra on 9/12/26.
//

import SwiftUI

/// One-time welcome card shown over the map to a new account (0 places): import or start from scratch.
/// Not dismissable, the user has to pick a choice.
struct GetStartedCard: View {

    // MARK: - State
    @AccessibilityFocusState private var titleFocused: Bool

    // MARK: - Private properties
    private let firstName: String?
    private let onImport: () -> Void
    private let onStartFromScratch: () -> Void

    // MARK: - Init
    init(firstName: String?,
         onImport: @escaping () -> Void,
         onStartFromScratch: @escaping () -> Void) {
        self.firstName = firstName
        self.onImport = onImport
        self.onStartFromScratch = onStartFromScratch
    }

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            titleView
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            Text("get_started.subtitle")
                .textStyle(.body, color: .textSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 6)

            VStack(spacing: 12) {
                choiceRow(symbol: "square.and.arrow.down",
                          title: "get_started.import.title",
                          subtitle: "get_started.import.subtitle",
                          filled: true,
                          action: onImport)
                choiceRow(symbol: "map",
                          title: "get_started.scratch.title",
                          subtitle: "get_started.scratch.subtitle",
                          filled: false,
                          action: onStartFromScratch)
            }
            .padding(.top, 24)

            Text("get_started.footer")
                .textStyle(.footnote, color: .textSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(.backgroundPrimary)
        }
        .shadow(color: .textPrimary.opacity(0.15), radius: 20, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear {
            titleFocused = true
        }
    }

    // MARK: - Subviews
    @ViewBuilder
    private var titleView: some View {
        Group {
            if let firstName, !firstName.isEmpty {
                Text("get_started.title_\(firstName)")
            } else {
                Text("get_started.title")
            }
        }
        .textStyle(.title2Semibold)
        .multilineTextAlignment(.center)
    }

    private func choiceRow(symbol: String,
                           title: LocalizedStringKey,
                           subtitle: LocalizedStringKey,
                           filled: Bool,
                           action: @escaping () -> Void) -> some View {
        let foreground: Color = filled ? .surface1 : .textPrimary
        let subtitleColor: Color = filled ? .surface1.opacity(0.85) : .textSecondary
        return Button(action: action) {
            HStack(spacing: 14) {
                IconTile(symbol: symbol,
                         color: filled ? .white : .dropinPrimary,
                         style: .tinted)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .textStyle(.bodySemibold, color: foreground)
                    Text(subtitle)
                        .textStyle(.footnote, color: subtitleColor)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .textStyle(.footnote, color: filled ? foreground : .textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(filled ? .dropinPrimary : .surface1)
                    .stroke(filled ? .clear : .hairline, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(subtitle))
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG

#Preview {
    ZStack {
        Color.backgroundSecondary
            .ignoresSafeArea()
        Color.overlayAlphaLayer
            .ignoresSafeArea()
        GetStartedCard(firstName: "John", onImport: {}, onStartFromScratch: {})
            .padding(.horizontal, 20)
    }
}

#endif
