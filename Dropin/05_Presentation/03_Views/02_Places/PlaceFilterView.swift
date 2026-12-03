//
//  PlaceFilterView.swift
//  Dropin
//
//  Created by baptiste sansierra on 10/4/26.
//

import SwiftUI

struct PlaceFilterView: View {
    
    // MARK: States & Bindings
    @State private var viewModel: PlaceFilterViewModel
    @State private var filter: PlaceFilter
    @Environment(\.dismiss) private var dismiss
    
    // MARK: private props
    let unselectOpacity: CGFloat = 0.5
    let disabledOpacity: CGFloat = 0.5

    // MARK: init
    init(viewModel: PlaceFilterViewModel) {
        self.viewModel = viewModel
        
        if let srcFilter = viewModel.filter.wrappedValue {
            filter = srcFilter
        } else {
            filter = PlaceFilter()
        }
    }
    
    // MARK: body
    var body: some View {
        VStack {
            headerView
            ScrollView {
                categoriesView
                Divider()
                    .padding(.leading)
                tagsView
            }
            Spacer()
            bottomView
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.PlaceFilter.sheet)
        .presentationBackground(.backgroundPrimary)
        .task { await viewModel.loadData() }
        .alertError(error: $viewModel.loadDataError)
    }
    
    // MARK: subviews
    private var headerView: some View {
        VStack {
            HStack {
                Text("place_filter_view.title")
                    .textStyle(.formSectionTitle, color: .textPrimary)
                    .padding(.leading)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    ZStack {
                        Circle()
                            .fill(.surface1)
                            .stroke(.hairline)
                            .frame(width: 35, height: 35)
                        Image(systemName: "multiply")
                            .textStyle(.body)
                    }
                    .padding(.trailing)
                }
            }
            .padding(.top, 25)
            Divider()
        }
    }
    
    private var categoriesView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("common.categories")
                    .textCase(.uppercase)
                    .textStyle(.formSectionTitle2, color: .textSecondary)
                Spacer()
                TextButton(text: "common.clear", textStyle: .smallButton) {
                    clearCategories()
                }
                .opacity(viewModel.categories.count > 0 ? 1 : 0)
            }
            .padding(.top, 10)
            .padding(.horizontal)
            
            if viewModel.categories.count > 0 {
                categoriesContentView
            } else {
                categoriesPlaceholderView
            }
        }
    }
    
    private var categoriesPlaceholderView: some View {
        placeholderView(title: "place_filter_view.category.placeholder.title",
                        body: "place_filter_view.category.placeholder.body")
    }

    private var categoriesContentView: some View {
        VStack(spacing: 0) {
            let hasSelectedCategories = !filter.categoryIDs.isEmpty || filter.includeUncategorized
            
            let str: LocalizedStringKey = hasSelectedCategories ?
            "place_filter_view.category.subtitle" :
            "place_filter_view.category.none.subtitle"
            Text(str)
                .textStyle(.caption, color: .textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.top, 5)
                .padding(.bottom, 5)
            
            FlowLayout(alignment: .leading) {
                CategoryView(name: String(localized: "common.uncategorized"),
                             color: .gray,
                             icon: nil,
                             style: .small)
                .if( !filter.includeUncategorized ) { view in
                    view.opacity(unselectOpacity)
                }
                .onTapGesture {
                    filter.includeUncategorized.toggle()
                }
                
                ForEach(viewModel.categories) { category in
                    CategoryView(category: category, style: .small)
                        .if( !filter.categoryIDs.contains(category.id) ) { view in
                            view.opacity(unselectOpacity)
                        }
                        .onTapGesture {
                            toggle(category)
                        }
                }
            }
            .padding(.top, 10)
            .padding(.horizontal)
            .padding(.bottom, 15)
        }
    }
    
    private var tagsView: some View {
        VStack(spacing: 0) {
            HStack {
                Text(String(localized: "common.tags").uppercased())
                    .textStyle(.formSectionTitle2, color: .textSecondary)
                Spacer()
                TextButton(text: "common.clear", textStyle: .smallButton) {
                    clearTags()
                }
                .opacity(viewModel.tags.count > 0 ? 1 : 0)
            }
            .padding(.top, 10)
            .padding(.horizontal)

            if viewModel.tags.count > 0 {
                tagsContentView
            } else {
                tagsPlaceholderView
            }
        }
    }

    private func placeholderView(title: LocalizedStringKey,
                                 body: LocalizedStringKey) -> some View {
        VStack(spacing: 0) {
            Text(title)
                .textStyle(.subheadlineSemibold)
                .frame(maxWidth: .infinity, alignment: .center)
            Text(body)
                .textStyle(.footnote, color: .textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 5)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 15)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(.clear)
                .stroke(.textTertiary, style: StrokeStyle(dash: [2, 3]))
        }
        .padding()
    }

    private var tagsPlaceholderView: some View {
        placeholderView(title: "place_filter_view.tag.placeholder.title",
                        body: "place_filter_view.tag.placeholder.body")
    }

    private var tagsContentView: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                let hasSelectedTags = !filter.tagIDs.isEmpty || filter.includeUntagged
                Picker("", selection: $filter.selectedTagFilterPolicy) {
                    ForEach(PlaceFilter.TagFilterPolicy.allCases, id: \.self) { policy in
                        Text(policy.displayName)
                            .tag(policy)
                    }
                }
                .accessibilityIdentifier(AccessibilityID.PlaceFilter.tagPolicy)
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.trailing, 5)
                .onChange(of: filter.selectedTagFilterPolicy) { oldValue, newValue in
                    if filter.selectedTagFilterPolicy == .all {
                        filter.includeUntagged = false
                    }
                }
                .disabled(!hasSelectedTags)
                
                let str: LocalizedStringKey = !hasSelectedTags ?
                "place_filter_view.tag.none.subtitle" :
                (filter.selectedTagFilterPolicy == .all ?
                 "place_filter_view.tag.all.subtitle" :
                    "place_filter_view.tag.any.subtitle")
                Text(str)
                    .textStyle(.caption, color: .textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .minimumScaleFactor(0.5)
                    .padding(.top, 5)
            }
            .padding(.horizontal)
            .padding(.top, 10)
            .padding(.bottom, 5)
            //.environment(\.locale, Locale(identifier: "fr"))
            
            FlowLayout(alignment: .leading) {
                TagView(name: String(localized: "placeholder.no_tags"),
                        color: .textPrimary,
                        style: filter.includeUntagged ? .selected : .unselected)
                .if( !filter.includeUntagged ) { view in
                    view.opacity(unselectOpacity)
                }
                .if( filter.selectedTagFilterPolicy == .any ) { view in
                    view.onTapGesture {
                        filter.includeUntagged.toggle()
                    }
                }
                .if( filter.selectedTagFilterPolicy == .all ) { view in
                    view.opacity(unselectOpacity)
                }
                
                ForEach(viewModel.tags) { tag in
                    TagView(name: tag.name,
                            color: tag.color,
                            style: filter.tagIDs.contains(tag.id) ? .selected : .unselected)
                    .if( !filter.tagIDs.contains(tag.id), action: { view in
                        view.opacity(unselectOpacity)
                    })
                    .onTapGesture {
                        toggle(tag)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top)
            
            if filter.selectedTagFilterPolicy == .all {
                Text("place_filter_view.tag.all.no_tags_footer")
                    .textStyle(.caption, color: .textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.top)
            }
        }
    }
    
    private var bottomView: some View {
        HStack(spacing: 0) {
            let disabled = viewModel.categories.count == 0 && viewModel.tags.count == 0
            SecondaryButton(text: "common.clear_all") {
                clear()
            }
            .disabled(disabled)
            .padding(.trailing)
            MainButton(text: "common.apply") {
                apply()
            }
            .disabled(disabled)
            .accessibilityIdentifier(AccessibilityID.PlaceFilter.apply)
        }
        .padding(.horizontal)
    }
    
    // MARK: private methods
    private func toggle(_ category: CategoryUIModel) {
        if filter.categoryIDs.contains(category.id) {
            filter.categoryIDs.remove(category.id)
        } else {
            filter.categoryIDs.insert(category.id)
        }
    }
    
    private func toggle(_ tag: TagUIModel) {
        if filter.tagIDs.contains(tag.id) {
            filter.tagIDs.remove(tag.id)
        } else {
            filter.tagIDs.insert(tag.id)
        }
    }

    private func clearCategories() {
        filter.categoryIDs.removeAll()
        filter.includeUncategorized = false
    }
    
    private func clearTags() {
        filter.tagIDs.removeAll()
        filter.includeUntagged = false
    }

    private func clear() {
        filter = PlaceFilter()
        apply()
    }

    private func apply() {
        defer {
            dismiss()
        }
        guard filter.isActive else {
            viewModel.filter.wrappedValue = nil
            return
        }
        viewModel.filter.wrappedValue = filter
    }
}

#if DEBUG

struct MockPlaceFilterView: View {

    var mock = MockContainer(empty: true)
    @State var filter: PlaceFilter? = PlaceFilter()

    init() {
    }
    
    var body: some View {
        mock.appContainer.createPlaceFilterView(filter: $filter)
    }
}

#Preview {
    @Previewable @State var presented: Bool = false
    ZStack {
        Color.purple.opacity(0.1)
        Button("TGL") {
            presented.toggle()
        }
    }
    .sheet(isPresented: $presented) {
        MockPlaceFilterView()
            .presentationDragIndicator(.visible)
    }
    .task {
        presented = true
    }
}
    
#endif
