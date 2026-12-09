//
//  EmptyStateIcon.swift
//  Dropin
//
//  Created by baptiste sansierra on 9/12/26.
//

import SwiftUI

struct EmptyStateIcon: View {

    enum Size { case big, regular, custom(CGFloat) }
    
    private var symbol: String       // SF Symbol in the middle
    private var tint: Color          // circle and symbol color
    private var decorated: Bool      // colored dots around it
    private var size: Size
    private var sizePt: CGFloat {
        switch size {
            case .big: 90
            case .regular: 60
            case .custom(let s): s
        }
    }

    init(symbol: String = "mappin",
         tint: Color = .dropinPrimary,
         decorated: Bool = false,
         size: Size = .big) {
        self.symbol = symbol
        self.tint = tint
        self.decorated = decorated
        self.size = size
    }
    
    var body: some View {
        ZStack {
            let sizePt = sizePt
            Circle()
                .fill(tint.opacity(0.15))
                .frame(width: sizePt)
            Image(systemName: symbol)
                .textStyle(.bodyBold, color: tint)
            if decorated {
                Circle()
                    .fill(ColorPalette.random(around: .yellow))
                    .frame(width: sizePt * 0.075)
                    .offset(x: sizePt * 0.3125, y: -sizePt * 0.125)
                Circle()
                    .fill(ColorPalette.random(around: .red))
                    .frame(width: sizePt * 0.05)
                    .offset(x: -sizePt * 0.225, y: sizePt * 0.2875)
                Circle()
                    .fill(ColorPalette.random(around: .blue))
                    .frame(width: sizePt * 0.0875)
                    .offset(x: -sizePt * 0.2375, y: -sizePt * 0.25)
            }
        }
    }
}


#Preview {
    VStack {
        EmptyStateIcon(decorated: true, size: .big)

        EmptyStateIcon(tint: .purple, decorated: false, size: .regular)

        EmptyStateIcon(decorated: false, size: .regular)

        EmptyStateIcon(decorated: true, size: .regular)

        EmptyStateIcon(decorated: false, size: .custom(35))
    }
}
