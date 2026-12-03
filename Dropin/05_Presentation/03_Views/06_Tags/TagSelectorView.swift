//
//  TagSelectorView.swift
//  Dropin
//
//  Created by baptiste sansierra on 2/8/25.
//

import SwiftUI
import SwiftData

struct TagSelectorView: View {

    // MARK: - State & Bindings
    @State private var viewModel: TagSelectorViewModel
    @Bindable private var place: PlaceUIModel
    @Environment(\.dismiss) private var dismiss

    // MARK: - Init
    init(viewModel: TagSelectorViewModel,
         place: PlaceUIModel) {
        self._viewModel = State(initialValue: viewModel)
        self.place = place
    }

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            headerView
                .padding(.top, 25)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !viewModel.placeTags.isEmpty {
                        section(title: Text("tag_selector.selected_count_\(viewModel.placeTags.count)")) {
                            FlowLayout(alignment: .leading) {
                                ForEach(viewModel.placeTags) { tag in
                                    TagView(name: tag.name, color: tag.color, style: .selected)
                                        .onTapGesture { removeTag(tag) }
                                }
                            }
                        }
                    }

                    section(title: Text("tag_selector.all")) {
                        FlowLayout(alignment: .leading) {
                            ForEach(viewModel.remainingTags) { tag in
                                TagView(name: tag.name, color: tag.color, style: .unselected)
                                    .onTapGesture { addTag(tag) }
                            }
                            if viewModel.showSuggestions {
                                ForEach(viewModel.suggestions) { suggestion in
                                    SuggestionChipView(name: suggestion.name, color: suggestion.color)
                                        .onTapGesture {
                                            createTag(name: suggestion.name, color: suggestion.colorHex)
                                        }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)
            }

            TagCreateView(existing: viewModel.tags.map({ $0.name }),
                          onCreate: createTag)

        }
        .background(Color.backgroundPrimary.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.TagSelector.sheet)
        .task {
            Task {
                do {
                    try await viewModel.loadTags()
                    viewModel.updateData(place)
                } catch {
                    assertionFailure("Couldn't load categories")
                }
            }
        }
    }

    // MARK: - Subviews
    private var headerView: some View {
        ZStack {
            VStack(spacing: 5) {
                Text("tag_selector.header")
                    .textStyle(.bodySemibold)
                    .frame(maxWidth: .infinity)
                Text("tag_selector.description")
                    .textStyle(.caption, color: .textSecondary)
            }
            HStack {
                Spacer()
                TextButton(text: "common.done", action: { dismiss() } )
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private func section<Title: View, Content: View>(title: Title,
                                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            title
                .textStyle(.formSectionTitle2)
                .textCase(.uppercase)
            content()
        }
    }

    private func addTag(_ tag: TagUIModel) {
        place.tags.append(tag)
        viewModel.updateData(place)
    }

    private func removeTag(_ tag: TagUIModel) {
        guard let index = place.tags.firstIndex(where: { $0.id == tag.id }) else {
            assertionFailure("Couldn't remove tag \(tag.name) from selection")
            return
        }
        place.tags.remove(at: index)
        viewModel.updateData(place)
    }
    
    private func createTag(name: String, color: String) {
        Task {
            let newTag = try await viewModel.createTag(name: name,
                                                       color: color)
            addTag(newTag)
        }
    }
}

#if DEBUG
struct MockTagSelectorView: View {
    var mock: MockContainer
    @State var place: PlaceUIModel
    @State var present: Bool = false

    var body: some View {
        VStack {
            if place.tags.count > 0 {
                FlowLayout(alignment: .leading) {
                    let sortedTags = place.tags.sorted(by: { $0.name < $1.name && $0.createdAt < $1.createdAt })
                    ForEach(sortedTags) { tag in
                        TagView(name: tag.name, color: tag.color)
                    }
                }
                .padding([.leading, .trailing, /*.bottom, .top*/])
            } else {
                Text(verbatim: "No tags")
            }

            MainButton(text: "go") {
                present.toggle()
            }
            .padding()
        }
        .sheet(isPresented: $present) {
            mock.appContainer.createTagSelectorView(place: place)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    init() {
        #if false
        let mock = MockContainer()
        self.mock = mock
        self.place = mock.getPlaceUIModel(1)
        #endif
        let mock = MockContainer(empty: true)
        self.mock = mock
        self.place = PlaceUIModel(name: "dummy", coordinates: .zero, address: nil)
    }
}

#Preview {
    MockTagSelectorView()
}

#endif
