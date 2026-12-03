//
//  CategorySelectorView.swift
//  Dropin
//
//  Created by baptiste sansierra on 4/8/25.
//

import SwiftUI
import SwiftData

// TODO: fix animation when keboard appears
struct CategorySelectorView: View {

    // MARK: - State & Bindings
    @State private var viewModel: CategorySelectorViewModel
    @Bindable private var place: PlaceUIModel
    @Environment(\.dismiss) private var dismiss

    // MARK: - init
    init(viewModel: CategorySelectorViewModel,
         place: PlaceUIModel) {
        self._viewModel = State(initialValue: viewModel)
        self.place = place
    }

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            headerView
                .padding(.top, 25)
                .padding(.horizontal, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    section(title: "category_selector.yours") {
                        listView
                    }
                    if viewModel.showSuggestions && !viewModel.suggestions.isEmpty {
                        section(title: "category_selector.suggestions") {
                            suggestionsView
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
            }
            .padding(.top, 16)

            CategoryCreateView(existing: viewModel.categories.map({ $0.name }),
                               onCreate: createCategory)
        }
        .background(Color.backgroundPrimary.ignoresSafeArea())
        .task {
            Task {
                do {
                    try await viewModel.loadCategories()
                } catch {
                    assertionFailure("Couldn't load categories")
                }
            }
        }
    }

    // MARK: - Header
    private var headerView: some View {
        VStack(spacing: 6) {
            Text("category_selector.header")
                .textStyle(.bodySemibold)
            Text("category_selector.description")
                .textStyle(.caption, color: .textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - List
    private var listView: some View {
        VStack(spacing: 0) {
            row(name: String(localized: "category_selector.none"),
                isSelected: place.category == nil) {
                noCategoryTile
            } action: {
                place.category = nil
                dismiss()
            }

            ForEach(viewModel.categories) { category in
                rowDivider
                row(name: category.name,
                    isSelected: place.category?.id == category.id) {
                    groupTile(category)
                } action: {
                    place.category = category
                    dismiss()
                }
            }
        }
        .background(.surface1, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(.hairline, lineWidth: 1)
        }
    }

    private var suggestionsView: some View {
        FlowLayout(alignment: .leading) {
            ForEach(viewModel.suggestions) { suggestion in
                SuggestionChipView(name: suggestion.name, color: suggestion.color)
                    .onTapGesture { createCategory(from: suggestion) }
            }
        }
    }

    @ViewBuilder
    private func section<Content: View>(title: LocalizedStringKey,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
            content()
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color(rgba: "#EEE5D5"))
            .frame(height: 1)
            .padding(.leading, 59)
    }

    @ViewBuilder
    private func row<Tile: View>(name: String,
                                 isSelected: Bool,
                                 @ViewBuilder tile: () -> Tile,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                tile()
                Text(name)
                    .textStyle(isSelected ? .bodySemibold : .body)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.dropinPrimary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(isSelected ? Color.dropinPrimary.opacity(0.1) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var noCategoryTile: some View {
        RoundedRectangle(cornerRadius: 9)
            .fill(.backgroundTertiary)
            .frame(width: 30, height: 30)
            .overlay {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.textTertiary)
            }
    }

    private func groupTile(_ category: CategoryUIModel) -> some View {
        RoundedRectangle(cornerRadius: 9)
            .fill(category.color)
            .frame(width: 30, height: 30)
            .overlay {
                IconView(icon: category.icon)
                    .sizeCallout()
                    .foregroundStyle(.white)
            }
    }
    
    // MARK: - private methods
    private func createCategory(name: String, color: String, icon: Icon) {
        Task {
            let newCategory = try await viewModel.createCategory(name: name,
                                                                 color: color,
                                                                 icon: icon)
            place.category = newCategory
            dismiss()
        }
    }

    /// Selected but the sheet stays open: the user may pick another one
    private func createCategory(from suggestion: CategorySuggestion) {
        Task {
            let newCategory = try await viewModel.createCategory(name: suggestion.name,
                                                                 color: suggestion.colorHex,
                                                                 icon: suggestion.icon)
            place.category = newCategory
        }
    }
}

#if DEBUG
struct MockCategorySelectorView: View {
    var mock: MockContainer
    @State var place: PlaceUIModel
    @State var present: Bool = false

    var body: some View {
        VStack {
            if let c = place.category {
                CategoryView(category: c)
            } else {
                Text(verbatim: "No category")
            }
            MainButton(text: "go") {
                present.toggle()
            }
            .padding()
        }
        .sheet(isPresented: $present) {
            mock.appContainer.createCategorySelectorView(place: place)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    init() {
        #if false
        let mock = MockContainer()
        self.mock = mock
        self.place = mock.getPlaceUIModel(0)
        #endif
        let mock = MockContainer(empty: true)
        self.mock = mock
        self.place = PlaceUIModel(name: "dummy", coordinates: .zero, address: nil)
    }
}

#Preview {
    MockCategorySelectorView()
}

#endif
