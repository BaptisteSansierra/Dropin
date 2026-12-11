//
//  GuestCardView.swift
//  Dropin
//
//  Created by baptiste sansierra on 10/12/26.
//

import SwiftUI

struct GuestCardView: View {

    enum Context { case sideMenu, settings }
    var context: Context
    var nPlaces: Int = 0
    var action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack(alignment: .center, spacing: 0) {
                    iconView
                    VStack(alignment: .leading, spacing: 0) {
                        Text("guest_card.title")
                            .textStyle(.sidebarTitle, color: .dropinPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(1)
                            .minimumScaleFactor(0.2)
                        Text(subtitle)
                            .textStyle(.footnote, color: .textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .minimumScaleFactor(0.5)
                            .padding(.top, 5)
                        if context == .sideMenu && nPlaces > 0 {
                            HStack {
                                Image(systemName: "iphone")
                                    .textStyle(.caption, color: .tipAccent)
                                Text("guest_card.n_places_\(nPlaces)")
                                    .textStyle(.caption, color: .tipAccent)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .multilineTextAlignment(.leading)
                                    .minimumScaleFactor(0.85)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 5)
                            .background {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.backgroundPrimary)
                            }
                            .padding(.top, 7)
                        }
                    }
                    .padding(.trailing, 25)
                }
                .padding(.vertical, 20)
                .background {
                    RoundedRectangle(cornerRadius: 15)
                        .fill(.surface1)
                        .stroke(.hairline)
                        .shadow(color: .textPrimary.opacity(0.08), radius: 10, x: 0, y: 8)
                }
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .onTapGesture(perform: action)

                HStack {
                    Spacer()
                    Image(systemName: "chevron.right")
                        .textStyle(.sidebarSubtitle, color: .textTertiary)
                        .padding(.leading, 8)
                        .padding(.trailing, 10)
                }
            }
            
            if context == .settings && nPlaces > 0 {
                Text("guest_card.footer_\(nPlaces)")
                    .textStyle(.cardFooter)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.top, 5)
            }
        }
    }
    
    private var iconView: some View {
        Group {
            switch context {
                case .sideMenu:
                    Circle()
                        .fill(.backgroundPrimary)
                        .frame(width: 53)
                        .overlay {
                            Image(systemName: "person")
                                .textStyle(.title2, color: .textTertiary)
                        }
                        .accessibilityHidden(true)
                        .padding(.leading, 15)
                        .padding(.trailing, 15)
                case .settings:
                    IconTile(symbol: "person")
                        .padding(.leading, 15)
                        .padding(.trailing, 15)
            }
        }
    }

    private var subtitle: LocalizedStringKey {
        switch context {
            case .sideMenu:
                if nPlaces == 0 {
                    "guest_card.subtitle.side_menu.empty"
                } else {
                    "guest_card.subtitle.side_menu"
                }
            case .settings:
                "guest_card.subtitle.settings"
        }
    }
}

#Preview {
    ZStack {
        Color.backgroundPrimary
            .ignoresSafeArea()
        VStack(spacing: 40) {
            GuestCardView(context: .sideMenu, action: {})
                .padding(.trailing, 60)
            GuestCardView(context: .sideMenu, nPlaces: 12, action: {})
                .padding(.trailing, 60)

            GuestCardView(context: .settings, action: {})
                .padding(.trailing, 60)
            GuestCardView(context: .settings, nPlaces: 12, action: {})
                .padding(.trailing, 60)
        }
        .padding()
    }
}
