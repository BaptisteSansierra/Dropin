//
//  SecondaryButton.swift
//  Dropin
//
//  Created by baptiste sansierra on 26/1/26.
//

import SwiftUI

struct SecondaryButton: View {
    
    private var text: LocalizedStringKey
    private var systemImage: String? = nil
    private var progress: DropinButton.Progress
    private var maxWidth: CGFloat?
    private var height: CGFloat
    private var strongStroke: Bool
    private let action: () -> Void
    
    init(text: LocalizedStringKey,
         systemImage: String? = nil,
         progress: DropinButton.Progress = .none,
         maxWidth: CGFloat? = .infinity,
         height: CGFloat = DropinApp.ui.button.height,
         strongStroke: Bool = false,
         action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.text = text
        self.progress = progress
        self.maxWidth = maxWidth
        self.height = height
        self.strongStroke = strongStroke
        self.action = action
    }
    
    var body: some View {
        DropinButton(text: text,
                     systemImage: systemImage,
                     maxWidth: maxWidth,
                     height: height,
                     background: .surface1,
                     foreground: .dropinPrimary,
                     stroke: strongStroke ? .dropinPrimary : .hairline,
                     progress: progress,
                     action: action)
    }
}

#Preview {
    VStack {
        MainButton(text: "Button3", systemImage: "1.square", action: {})
        SecondaryButton(text: "Button2", systemImage: "2.square",
                        strongStroke: true, action: {})
        SecondaryButton(text: "Button2", systemImage: "3.square", action: {})
        SecondaryButton(text: "Button1", action: {})
    }
    .padding(.horizontal, 15)
}
