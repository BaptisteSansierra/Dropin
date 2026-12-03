//
//  SpectrumColorPickerSheetView.swift
//  Dropin
//
//  Created by baptiste sansierra on 1/10/26.
//

import SwiftUI

struct SpectrumColorPickerSheetView: View {
    
    @Binding var color: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("common.color")
                    .textStyle(.formSectionTitle, color: .textPrimary)
                Spacer()
                Button(action: {
                    dismiss()
                }, label: {
                    ZStack {
                        Circle()
                            .fill(.backgroundPrimary)
                            .frame(width: 35)
                        Image(systemName: "multiply")
                            .textStyle(.body)
                    }
                })
            }
            .padding(.horizontal)
            .padding(.top, 20)

            sectionTitle("color_picker.palette")
            // A palette pick ends the edition
            PaletteSwatchRow(count: 12, selection: $color) { _ in
                dismiss()
            }
            .padding(.horizontal)

            sectionTitle("color_picker.custom")
            SpectrumColorPickerView(color: $color)
                .frame(maxHeight: .infinity)
                .padding(.horizontal)
            /*
            SecondaryButton(text: "common.randomize") {
                color = Color.random()
            }
            .padding(.top)
            .padding(.horizontal)
             */
            Spacer(minLength: 0)
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textStyle(.formSectionTitle2)
            .textCase(.uppercase)
            .padding(.horizontal)
            .padding(.top, 20)
            .padding(.bottom, 8)
    }
}

#Preview {
    @Previewable @State var color = Color.random()
    
    SpectrumColorPickerView(color: $color)
}

