//
//  IconTile.swift
//  Dropin
//
//  Created by baptiste sansierra on 9/12/26.
//

import SwiftUI

struct IconTile: View {
    enum Style { case filled, tinted }

    private let symbol: String
    private var color: Color
    private var style: Style
    private var size: CGFloat
    
    init(symbol: String,
         color: Color = .dropinPrimary,
         style: Style = .tinted,
         size: CGFloat = 34) {
        self.symbol = symbol
        self.color = color
        self.style = style
        self.size = size
    }
    
    var body: some View {
        Image(systemName: symbol)
            .textStyle(.subheadline,
                       color: style == .tinted ? color : .white)
            .frame(width: size, height: size)
            .background(content: {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(style == .tinted ? 0.12 : 1))
            })
    }
}

#Preview {
    VStack(spacing: 4) {
        IconTile(symbol: "magnifyingglass")
        IconTile(symbol: "location.fill")
        IconTile(symbol: "mappin.and.ellipse")
            .padding(.bottom, 40)
        
        IconTile(symbol: "mappin.and.ellipse")
        IconTile(symbol: "tag")
        IconTile(symbol: "lock")
            .padding(.bottom, 40)
        
        IconTile(symbol: "mappin", color: Color(rgba: "588B8B"), style: .filled)
        IconTile(symbol: "ruler", color: Color(rgba: "B08A4E"), style: .filled)
        IconTile(symbol: "rectangle.3.group", color: Color(rgba: "5B8B9E"), style: .filled)
    }
}
