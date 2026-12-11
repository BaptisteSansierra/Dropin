//
//  HintView.swift
//  Dropin
//
//  Created by baptiste sansierra on 11/12/26.
//

import SwiftUI

struct HintView: View {
    
    var text: LocalizedStringKey
    var didPressGotIt: (() -> Void)? = nil

    var body: some View {
        VStack {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.max")
                    .textStyle(.subheadline, color: .tipAccent)
                    .accessibilityHidden(true)
                Text(text)
                    .textStyle(.footnote, color: .textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let didPressGotIt = didPressGotIt {
                HStack {
                    Spacer()
                    TextButton(text: "hint_view.got_it",
                               textStyle: .xSmallButton) {
                        didPressGotIt()
                    }
                }
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(.backgroundPrimary)
        }
    }
}

#Preview {
    @Previewable @State var secondTipVisible = true
    
    ZStack {
        Color.surface1
            .ignoresSafeArea()
        VStack {
            HintView(text: "add_place_menu.tip")

            HintView(text: "add_place_menu.tip") {
                secondTipVisible = false
            }
            .opacity(secondTipVisible ? 1 : 0)
        }
        .padding()
    }
}


//private var tipView: some View {
//    HStack(alignment: .top, spacing: 10) {
//        Image(systemName: "lightbulb.max")
//            .textStyle(.subheadline, color: .tipAccent)
//            .accessibilityHidden(true)
//        Text("add_place_menu.tip")
//            .textStyle(.footnote, color: .textSecondary)
//            .fixedSize(horizontal: false, vertical: true)
//            .frame(maxWidth: .infinity, alignment: .leading)
//    }
//    .padding(12)
//    .background {
//        RoundedRectangle(cornerRadius: 12)
//            .fill(.backgroundPrimary)
//    }
//}
