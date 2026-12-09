//
//  CategoryDetailsView.swift
//  Dropin
//
//  Created by baptiste sansierra on 15/9/25.
//

import SwiftUI

struct CategoryDetailsView: View {
    
    // MARK: - State & Bindings
    @State private var viewModel: CategoryDetailsViewModel
    /// The current color, then proposed ones
    @State private var paletteColors: [Color]
    
    // MARK: - Env
    @Environment(\.dismiss) private var dismiss
    
    private var blurEffectHeight: CGFloat {
        DropinApp.ui.button.height + 50 + UIApplication.rootBottomSafeArea()
    }
    private var activePlaces: [PlaceUIModel] {
        viewModel.places.filter { $0.isActive }
    }

    // MARK: - Init
    init(viewModel: CategoryDetailsViewModel) {
        self.viewModel = viewModel
        _paletteColors = State(initialValue: [viewModel.categoryColor] + ColorPalette.swatches(count: 5))
    }
    
    // MARK: - Body
    var body: some View {
        ZStack {
            VStack(alignment: .center) {
                HStack {
                    Spacer()
                    CategoryView(category: viewModel.category)
                    Spacer()
                }
                .padding(.top, 15)
                .padding(.bottom, 20)
                
                nameView
                
                colorView
                
                iconView
                
                placesView
                
                Spacer()
            }
            deleteButton
        }
        .taskOnce { await viewModel.fetchPlaces() }
        .alertError(error: $viewModel.genericError)
        .alertOk(isPresented: $viewModel.showingNameExistsAlert,
                 title: "category_form.error.name_duplicate")
        .ignoresSafeArea(edges: .bottom)
        .background(.backgroundSecondary)
        .toolbar {
            if activePlaces.count > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.pushCategoryMapView()
                    } label: {
                        Image(systemName: "globe.europe.africa")
                    }
                }
            }
        }
        .alert("alert.remove_category_title",
               isPresented: $viewModel.showingRemoveAlert) {
            Button("common.cancel", role: .cancel) { }
            Button("common.delete", role: .destructive) {
                Task {
                    do {
                        try await viewModel.softDeleteCategory()
                        dismiss()
                    } catch {
                        Log.error("Could not delete category \(viewModel.category.name): \(error)")
                    }
                }
            }
        } message: {
            if activePlaces.count > 0 {
                Text("alert.remove_category_body_\(viewModel.category.name)_\(activePlaces.count)")
            } else {
                Text("alert.remove_category_empty_body_\(viewModel.category.name)")
            }
        }
        .fullScreenCover(isPresented: $viewModel.showingMarkerList) {
            MarkerListView(selected: Binding<Icon>(
                get: {
                    return viewModel.category.icon
                }, set: { value in
                    viewModel.category.icon = value
                    Task {
                        // shows popup if throw
                        try? await viewModel.updateCategory()
                    }
                }))
        }
    }
    
    // MARK: - Subviews
    private var nameView: some View {
        VStack(alignment: .leading) {
            Text("common.category_name")
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
                .padding(.leading)
            ZStack {
                RoundedRectangle(cornerSize: 8)
                    .fill(.surface1)
                    .stroke(.hairline)
                    .frame(height: 45)
                    .padding(.horizontal)
                TextField("common.category_name", text: $viewModel.category.name)
                    .textStyle(.body)
                    .background(.clear)
                    .padding(.vertical, 0)
                    .padding(.horizontal, 30)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit {
                        updateCategory()
                    }
            }
        }
    }
    
    private var colorView: some View {
        VStack(alignment: .leading) {
            Text("common.category_color")
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
                .padding(.leading)
                .padding(.top, 10)
            ZStack {
                RoundedRectangle(cornerSize: 8)
                    .fill(.surface1)
                    .stroke(.hairline)
                    .frame(height: 45)
                    .padding(.horizontal)
                HStack() {
                    PaletteSwatchRow(colors: paletteColors, selection: $viewModel.categoryColor, followsSelection: true) { color in
                        viewModel.category.color = color
                        updateCategory()
                    }
                    .padding(.leading, 30)
                    SpectrumColorPicker(color: $viewModel.categoryColor, didEnd: {
                        // Update storage
                        updateCategory()
                    })
                    .frame(width: 30, height: 30)
                    .padding(.horizontal, 30)
                    .onChange(of: viewModel.categoryColor) { oldValue, newValue in
                        // Update local category
                        viewModel.category.color = viewModel.categoryColor
                    }
                }
            }
        }
    }
    
    private var iconView: some View {
        VStack(alignment: .leading) {
            Text("common.category_symbol")
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
                .padding(.leading)
                .padding(.top, 10)
            ZStack {
                RoundedRectangle(cornerSize: 8)
                    .fill(.surface1)
                    .stroke(.hairline)
                    .frame(height: 45)
                    .padding(.horizontal)
                
                HStack {
                    ZStack(alignment: .center) {
                        RoundedRectangle(cornerSize: 8)
                            .fill(viewModel.category.color.opacity(0.15))
                            .strokeBorder(.hairline)
                            .frame(height: 30)
                            .frame(width: 30)
                            .foregroundStyle(.clear)
                        IconView(icon: viewModel.category.icon)
                            .sizeCaption()
                    }
                    .padding(.leading, 30)
                    Spacer()
                    TextButton(text: "common.change", textStyle: .xSmallButton) {
                        viewModel.showingMarkerList.toggle()
                    }
                    .padding(.trailing, 30)
                }
            }
        }
    }
    
    @ViewBuilder
    private var placesView: some View {
        if viewModel.loadingPlaces {
            VStack(alignment: .leading) {
                ProgressView()
            }
        } else {
            VStack(alignment: .leading) {
                if activePlaces.count == 0 {
                    Text("common.places")
                        .textStyle(.formSectionTitle2)
                        .textCase(.uppercase)
                        .padding(.leading)
                        .padding(.top, 10)
                    placePlaceholder
                } else {
                    Text("common.related_places")
                        .textStyle(.formSectionTitle2)
                        .textCase(.uppercase)
                        .padding(.leading)
                        .padding(.top, 10)
                    
                    ScrollView {
                        LazyVStack(spacing: 15) {
                            ForEach(activePlaces) { place in
                                placeRow(place)
                            }
                        }
                        .padding(.top, 5)
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                    .scrollContentBackground(.hidden)
                    .safeAreaInset(edge: .bottom) {
                        Color.clear
                            .frame(height: blurEffectHeight - UIApplication.rootBottomSafeArea())
                    }
                    // Selected place sheet
                    .sheet(item: $viewModel.selectedPlaceId,
                           onDismiss: {
                        viewModel.selectedPlaceId = nil
                    }) { placeId in
                        createPlaceDetailsSheetView()
                            .presentationDetents([.medium, .large])
                            .presentationCornerRadius(20)
                            .presentationBackground(.backgroundPrimary)
                    }
                }
            }
        }
    }
    
    private var placePlaceholder: some View {
        VStack(spacing: 0) {
            EmptyStateIcon(tint: viewModel.category.color, size: .regular)
            Text("category_detail.place.placeholder.title_\("'\(viewModel.category.name)'")")
                .textStyle(.cardTitle)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            Text("category_detail.place.placeholder.body")
                .textStyle(.cardBody)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.top, 5)
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 10)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(.clear)
                .stroke(.textTertiary, style: StrokeStyle(dash: [2, 3]))
        }
        .padding(.horizontal, 15)
    }
    
    private func placeRow(_ place: PlaceUIModel) -> some View {
        PlaceRowView(place: place, locationManager: viewModel.locationManager)
            .swipeActions(allowsFullSwipe: false) {
                Button() {
                    guard let idx = viewModel.places.firstIndex(where: { place.id == $0.id }) else { return }
                    // Remove the place from category list so UI is updated
                    viewModel.places.remove(at: idx)
                    // Remove the category from place and update the database from it
                    nullifyPlaceCategory(place)
                } label: {
                    Text("common.unlink")
                }
                .tint(.destructive)
            }
            .onTapGesture {
                viewModel.selectedPlaceId = place.id
            }
    }
    
    private var deleteButton: some View {
        VStack(alignment: .center) {
            Spacer()
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask(LinearGradient(colors: [.clear, // top → no blur visible
                                                  .black.opacity(0.7),
                                                  .black.opacity(0.9),
                                                  .black,
                                                  .black,
                                                  .black,
                                                  .black], // bottom → full blur visible
                                         startPoint: .top,
                                         endPoint: .bottom))
                    .frame(height: blurEffectHeight)
                
                DestructiveButton(text: "common.delete_category", style: .bordered) {
                    viewModel.showingRemoveAlert = true
                }
                .padding(.horizontal)
                .padding(.bottom, UIApplication.rootBottomSafeArea())
            }
        }
    }
    
    // MARK: private methods
    private func updateCategory() {
        Task {
            // shows popup if throw
            try? await viewModel.updateCategory()
        }
    }
    
    private func nullifyPlaceCategory(_ place: PlaceUIModel) {
        Task {
            // shows popup if throw
            try await viewModel.nullifyPlaceCategory(place)
        }
    }
    
    private func createPlaceDetailsSheetView() -> PlaceSheetView {
        guard let selectedPlaceId = viewModel.selectedPlaceId else {
            fatalError("selectedPlaceId undefined")
        }
        guard let index = viewModel.places.firstIndex(where: { $0.id == selectedPlaceId }) else {
            fatalError("couldn't find place with id \(selectedPlaceId)")
        }
        return viewModel.createPlaceSheetView(place: viewModel.places[index])
    }
}


#if DEBUG

struct MockCategoryDetailsView: View {
    var mock: MockContainer
    @State private var category: CategoryUIModel

    var body: some View {
        mock.appContainer.createCategoryDetailsView(category: category)
    }
    
    init() {
        #if false
        self.mock = MockContainer()
        self.category = mock.getCategoryUIModel(2)
        #else
        self.mock = MockContainer(empty: true)
        let c = Category(name: "Restaurant",
                         color: ColorPalette.random(around: .red).hex,
                         icon: Icon(sf: "fork.knife.circle.fill")!)
        self.category = CategoryMapper.toUI(c)
        #endif
    }
}

#Preview {
    NavigationStack {
        MockCategoryDetailsView()
    }
    .environment(AppSettings())
}

#endif
