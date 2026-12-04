//
//  CloseButton.swift
//  Dropin
//
//  Created by baptiste sansierra on 14/7/26.
//

import SwiftUI

struct CloseButton: View {

    private let action: () -> Void
    private let size: CGFloat

    var body: some View {
        Button(action: action) {
            Circle()
            .fill(.surface2)
            .stroke(.hairline)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "multiply")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.textSecondary)
            }
        }
    }

    init(size: CGFloat = 36, action: @escaping () -> Void) {
        self.size = size
        self.action = action
    }
}

#Preview {
    ZStack {
        Color.backgroundPrimary.ignoresSafeArea()
        CloseButton(action: {
            print("close")
        })
        .padding(32)
    }
}
