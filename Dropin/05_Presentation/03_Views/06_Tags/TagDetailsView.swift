//
//  TagDetailsView.swift
//  Dropin
//
//  Created by baptiste sansierra on 12/9/25.
//

import SwiftUI

struct TagDetailsView: View {
    
    // MARK: - State & Bindings
    @State private var viewModel: TagDetailsViewModel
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
    init(viewModel: TagDetailsViewModel) {
        self.viewModel = viewModel
        _paletteColors = State(initialValue: [viewModel.tagColor] + ColorPalette.swatches(count: 5))
    }
    
    // MARK: - Body
    var body: some View {
        ZStack {
            VStack(alignment: .center) {
                HStack {
                    Spacer()
                    TagView(name: viewModel.tag.name,
                            color: viewModel.tag.color)
                    Spacer()
                }
                .padding(.top, 15)
                .padding(.bottom, 20)
                
                nameView
                
                colorView
                
                placesView
                
                Spacer()
            }
            deleteButton
        }
        .taskOnce { await viewModel.fetchPlaces() }
        .alertError(error: $viewModel.genericError)
        .alertOk(isPresented: $viewModel.showingNameExistsAlert,
                 title: "tag_form.error.name_duplicate")
        .toolbar {
            if activePlaces.count > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.pushTagMapView(tagId: viewModel.tag.id)
                    } label: {
                        Image(systemName: "globe.europe.africa")
                    }
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .background(.backgroundSecondary)
        .alert("alert.remove_tag_title",
               isPresented: $viewModel.showingRemoveAlert) {
            Button("common.cancel", role: .cancel) { }
            Button("common.delete", role: .destructive) {
                Task {
                    do {
                        try await viewModel.softDeleteTag()
                        dismiss()
                    } catch {
                        Log.error("Could not delete tag \(viewModel.tag.name): \(error)")
                    }
                }
            }
        } message: {
            if viewModel.places.count > 0 {
                Text("alert.remove_tag_body_\(viewModel.tag.name)_\(activePlaces.count)")
            } else {
                Text("alert.remove_tag_empty_body_\(viewModel.tag.name)")
            }
        }
    }
    
    // MARK: - Subviews
    private var nameView: some View {
        VStack(alignment: .leading) {
            Text("common.tag_name")
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
                .padding(.leading)
            ZStack {
                RoundedRectangle(cornerSize: 8)
                    .fill(.surface1)
                    .stroke(.hairline)
                    .frame(height: 45)
                    .padding(.horizontal)
                TextField("common.tag_name", text: $viewModel.tag.name)
                    .textStyle(.body)
                    .background(.clear)
                    .padding(.vertical, 0)
                    .padding(.horizontal, 30)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit {
                        updateTag()
                    }
            }
        }
    }
    
    private var colorView: some View {
        VStack(alignment: .leading) {
            Text("common.tag_color")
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
                    PaletteSwatchRow(colors: paletteColors, selection: $viewModel.tagColor, followsSelection: true) { color in
                        viewModel.tag.color = color
                        updateTag()
                    }
                    .padding(.leading, 30)
                    /*
                    ColorPicker(String(""), selection: $viewModel.tagColor, supportsOpacity: false)
                        .labelsHidden()
                        .padding(.leading, 40)
                        .padding(.trailing, 40)
                        .onChange(of: viewModel.tagColor) { oldValue, newValue in
                            viewModel.tag.color = viewModel.tagColor
                            updateTag()
                        }
                     */
                    SpectrumColorPicker(color: $viewModel.tagColor, didEnd: {
                        // Update storage
                        updateTag()
                    })
                    .frame(width: 30, height: 30)
                    .padding(.horizontal, 30)
                    .onChange(of: viewModel.tagColor) { oldValue, newValue in
                        // Update local color
                        viewModel.tag.color = viewModel.tagColor
                    }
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
                        .padding(.horizontal)
                        .padding(.top)
                    //Divider()
                    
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
            EmptyStateIcon(tint: viewModel.tag.color, size: .regular)
            Text("tag_detail.place.placeholder.title_\("'\(viewModel.tag.name)'")")
                .textStyle(.cardTitle)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            Text("tag_detail.place.placeholder.body")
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
                    guard let tagIdx = place.tags.firstIndex(where: { viewModel.tag.id == $0.id }) else { return }
                    // Remove the place from tag list so UI is updated
                    viewModel.places.remove(at: idx)
                    // Remove the tag in place list and update the database from it
                    unlinkPlaceFromTag(place, at: tagIdx)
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
                
                DestructiveButton(text: "common.delete_tag", style: .bordered) {
                    viewModel.showingRemoveAlert = true
                }
                .padding(.horizontal)
                .padding(.bottom, UIApplication.rootBottomSafeArea())
            }
        }
    }
    
    // MARK: private methods
    private func updateTag() {
        Task {
            // alert will pop if fails
            try await viewModel.updateTag()
        }
    }
    
    private func unlinkPlaceFromTag(_ place: PlaceUIModel, at tagIdx: Int) {
        Task {
            // alert will pop if fails
            try await viewModel.unlinkPlaceFromTag(place, at: tagIdx)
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

struct MockTagDetailsView: View {
    var mock: MockContainer
    @State private var tag: TagUIModel

    var body: some View {
        mock.appContainer.createTagDetailsView(tag: tag)
    }
    
    init() {
        #if false
        let mock = MockContainer()
        self.mock = mock
        self.tag = mock.getTagUIModel(1)
        #else
        self.mock = MockContainer(empty: true)
        let t = Tag(name: "To see",
                    color: ColorPalette.random(around: .yellow).hex)
        self.tag = TagMapper.toUI(t)
        #endif
    }
}

#Preview {
    NavigationStack {
        MockTagDetailsView()
    }
    .environment(AppSettings())
}

#endif
