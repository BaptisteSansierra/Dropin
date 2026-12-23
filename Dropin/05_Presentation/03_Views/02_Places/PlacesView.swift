//
//  PlacesView.swift
//  Dropin
//
//  Created by baptiste sansierra on 19/7/25.
//

import SwiftUI

struct PlacesView: View {
        
    // MARK: - States & Bindings
    @State private var viewModel: PlacesViewModel
    @Binding private var showingSideMenu: Bool
    @Environment(RootView.ActionBus.self) private var actionBus

    // MARK: - Init
    init(viewModel: PlacesViewModel, showingSideMenu: Binding<Bool>) {
        self.viewModel = viewModel
        self._showingSideMenu = showingSideMenu
    }
    
    // MARK: - Body
    var body: some View {
        NavigationStack(path: $viewModel.coordinator.path) {
            GeometryReader { proxy in
                ZStack {
                    viewModel.createPlacesMapView(navBarHeight: viewModel.navBarHeight)
                        .opacity(viewModel.selectedTab == 0 ? 1 : 0)
                        .ignoresSafeArea()
                    
                    viewModel.createPlacesListView()
                        .opacity(viewModel.selectedTab == 1 ? 1 : 0)
                    
                    customTabView
                    
                    // Navigation bar background
                    VStack {
                        Rectangle()
                            //.fill(.ultraThinMaterial)
                            .fill(viewModel.selectedTab == 0 ? .backgroundPrimary.opacity(0.25) : .clear )
                            .frame(height: viewModel.navBarHeight)
                            .onChange(of: proxy.frame(in: .global)) { oldValue, newValue in
                                viewModel.navBarHeight = proxy.safeAreaInsets.top
                            }
                            .onAppear {
                                viewModel.navBarHeight = proxy.safeAreaInsets.top
                            }
                            //.background(.thinMaterial)
                        Spacer()
                    }
                    .ignoresSafeArea(edges: .top)

                    getStartedOverlay
                }
                .onAppear {
                    onAppearCallback()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Hidden behind the get started card
                if !viewModel.showingGetStarted {
                    DropinToolbar.Burger(showingSideMenu: $showingSideMenu)
                }
                
                DropinToolbar.Logo()

                if !viewModel.showingGetStarted {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        trailingToolbarContent
                            .tint(.dropinPrimary)
                    }
                }
            }
            .navigationDestination(for: NavigationItem.self) { navigationItem in
                resolveDestination(navigationItem: navigationItem)
            }
            .onAppear(perform: {
                if !viewModel.locationManager.isAuthorized {
                    if viewModel.sortPolicy == .distance {
                        viewModel.sortPolicy = .alphabetically
                    }
                }
            })
            .onChange(of: showingSideMenu) { _, newValue in
                guard newValue else { return }
                // Hide sheet overlays if any
                viewModel.isPresenting = true
            }
            .onChange(of: viewModel.showingFilter) { _, newValue in
                guard newValue else { return }
                // Hide sheet overlays if any
                viewModel.isPresenting = true
            }
            .onChange(of: viewModel.syncStatus.lastSyncedAt) {
                Task {
                    await reloadPlaces()
                    // Only after a successful sync: before the first pull, an existing account has no local place
                    viewModel.showGetStartedIfNeeded()
                }
            }
            .onChange(of: viewModel.importsEventProvider.lastImportedAt) {
                Task {
                    await reloadPlaces()
                }
            }
            .onChange(of: viewModel.locationManager.lastKnownLocation) { _, position in
                viewModel.userMoved(to: position)
            }
        }
        .onReceive(actionBus.actionPublisher) { handleAction($0) }
        .task {
            Task {
                try await viewModel.loadPlaces()
                // Guests never sync: decided on the local places
                if viewModel.isGuest {
                    viewModel.showGetStartedIfNeeded()
                }
            }
        }
        .accentColor(.dropinSecondary)
        // Filtering sheet
        .sheet(isPresented: $viewModel.showingFilter) {
            viewModel.createPlaceFilterView()
        }
        // Selected place sheet
        .sheet(item: $viewModel.selectedPlaceId,
               onDismiss: {
            viewModel.selectedPlaceId = nil
            viewModel.detailSheetDetent = .medium
        }) { placeId in
            createPlaceDetailsSheetView()
                .presentationDetents([.medium, .large], selection: $viewModel.detailSheetDetent)
                .presentationCornerRadius(20)
                .presentationBackground(.backgroundPrimary)
        }
    }
    
    // MARK: subviews
    @ViewBuilder
    private var trailingToolbarContent: some View {
        HStack(spacing: 0) {
            Button("common.organize_by_category",
                   systemImage: viewModel.currentFilter == nil ?
                     "line.3.horizontal.decrease" :
                     "line.3.horizontal.decrease.circle.fill") {
                viewModel.showingFilter.toggle()
            }
            .accessibilityIdentifier(AccessibilityID.Places.filterButton)
            .frame(width: 44)

            if viewModel.selectedTab == 0 {
                // Legacy (+) button
                //PlusToolbarView(toggleValue: $viewModel.showingCreatePlaceMenu)
                //    .frame(width: 44)
            } else {
                Menu("common.sort", systemImage: "arrow.up.arrow.down") {
                    Picker("common.sort", selection: $viewModel.sortPolicy) {
                        Text("common.sort.by_distance")
                            .textStyle(.body)
                            .tag(PlaceSortPolicy.distance)
                        Text("common.sort.by_name")
                            .textStyle(.body)
                            .tag(PlaceSortPolicy.alphabetically)
                        Text("common.sort.by_creation_date")
                            .textStyle(.body)
                            .tag(PlaceSortPolicy.createdAt)
                    }
                    .pickerStyle(.inline)
                    .frame(width: 44)
                }
                .onChange(of: viewModel.sortPolicy) { oldValue, newValue in
                    // Do not allow distance filtering if location access is not granted
                    if !viewModel.locationManager.isAuthorized && newValue == .distance {
                        viewModel.showAuthLocAlert.toggle()
                        viewModel.sortPolicy = oldValue
                    }
                }
                .alert("common.loc_auth_missing", isPresented: $viewModel.showAuthLocAlert) {
                    Button("common.open_settings") {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        UIApplication.shared.open(url)
                    }
                    Button("common.cancel") {}
                } message: {
                    Text("common.loc_auth_required")
                }
            }
        }
    }

    /// Not dismissable: the overlay swallows taps, the user has to pick a choice
    private var getStartedOverlay: some View {
        ZStack {
            if viewModel.showingGetStarted {
                Color.overlayAlphaLayer
                    .ignoresSafeArea()
                    .transition(.opacity)
                GetStartedCard(firstName: viewModel.firstName,
                               onImport: { viewModel.completeGetStarted(import: true) },
                               onStartFromScratch: { viewModel.completeGetStarted(import: false) })
                .padding(.horizontal, 20)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: viewModel.showingGetStarted)
    }

    private var customTabView: some View {
        VStack(spacing: 0) {
            Spacer()
            Divider()
            ZStack {
                Rectangle()
                    .frame(height: DropinApp.ui.mainTabBarHeight)
                    .foregroundStyle(.backgroundPrimary.opacity(0.1))
                Rectangle()
                    .frame(height: DropinApp.ui.mainTabBarHeight)
                    .foregroundStyle(.ultraThinMaterial)
                
                HStack {
                    Spacer()
                    ZStack(alignment: .center) {
                        Circle()
                            .fill(.surface1)
                            .frame(width: 55)
                            .shadow(color: .dropinPrimary.opacity(0.4),
                                    radius: 10)
                        Circle()
                            .fill(.dropinPrimary)
                            .frame(width: 47)
                        Image(systemName: "plus")
                            .textStyle(.bodyBold, color: .surface1)
                            // + becomes x while the add place menu is displayed
                            .rotationEffect(.degrees(viewModel.showingCreatePlaceMenu ? 45 : 0))
                            .animation(.spring(duration: 0.3), value: viewModel.showingCreatePlaceMenu)
                    }
                    .contentShape(Circle())
                    .onTapGesture {
                        viewModel.showingCreatePlaceMenu.toggle()
                    }
                    // Hidden behind the get started card
                    .opacity(viewModel.showingGetStarted ? 0 : 1)
                    .animation(.spring(duration: 0.3), value: viewModel.showingGetStarted)
                    Spacer()
                }
                .rotationEffect(.radians(viewModel.selectedTab == 0 ? .pi : 0))
                .scaleEffect(x: viewModel.selectedTab == 0 ? 1 : 0,
                             y: viewModel.selectedTab == 0 ? 1 : 0)
                .animation(.easeOut(duration: 0.15),
                           value: viewModel.selectedTab)
                .offset(y: -50)

                VStack {
                    let unselectedColor = Color.textTertiary
                    //let unselectedColor = Color(light: Color(rgba: "666666"),
                    //                            dark: Color(rgba: "AAAAAA"))

                    HStack(alignment: .top) {
                        Button {
                            viewModel.selectedTab = 0
                        } label: {
                            let color = viewModel.selectedTab == 0 ? .dropinPrimary : unselectedColor
                            Spacer()
                            Label {
                                Text("common.map")
                                    .textStyle(.tabBarTxt, color: color)
                            } icon: {
                                Image(systemName: "map")
                                    .textStyle(.tabBarImg, color: color)
                            }
                            .labelStyle(CenteredLabelStyle())
                            Spacer()
                        }
                        .accessibilityIdentifier(AccessibilityID.Places.mapTab)
                        .disabled(viewModel.showingCreatePlaceMenu)
                        Button {
                            viewModel.selectedTab = 1
                        } label: {
                            let color = viewModel.selectedTab == 1 ? .dropinPrimary : unselectedColor
                            Spacer()
                            Label {
                                Text("common.list")
                                    .textStyle(.tabBarTxt, color: color)
                            } icon: {
                                Image(systemName: "list.bullet")
                                    .textStyle(.tabBarImg, color: color)
                            }
                            .labelStyle(CenteredLabelStyle())
                            Spacer()
                        }
                        .accessibilityIdentifier(AccessibilityID.Places.listTab)
                        .disabled(viewModel.showingCreatePlaceMenu)
                    }
                    Spacer()
                        .frame(height: 15)
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: private methods
    private func createPlaceEditView(placeId: UUID) -> PlaceEditView {
        guard let index = viewModel.places.firstIndex(where: { $0.id == placeId }) else {
            fatalError("couldn't find any place '\(placeId)' in list")
        }
        return viewModel.createPlaceEditView(place: viewModel.places[index])
    }
    
    @ViewBuilder
    private func resolveDestination(navigationItem: NavigationItem) -> some View {
        switch navigationItem {
            case .placeEditView(let placeId):
                createPlaceEditView(placeId: placeId)
            case .lookupPlacesView:
                viewModel.createLookupPlacesView()
            case .lookupPlacesEditView(let placeRef):
                viewModel.createLookupPlacesView(place: placeRef.place)
            case .placeCreateView:
                // WARN: Here we expect to have a draftPace defined already
                //       PlaceCreateView rely on it
                viewModel.createPlaceCreateView()
                    .onDisappear {
                        viewModel.draftPlace = nil
                    }
            // development cases
            case .undefinedDummyView:
                ZStack {
                    Color.orange
                    Text(verbatim: "To be implemented...")
                }
            default:
                ZStack {
                    Color.orange
                    Text(verbatim: "Undefined navigation item")
                }
                .onAppear {
                    assertionFailure("undefined navigation item \(navigationItem)")
                }
        }
    }
    
    private func onAppearCallback() {
//        guard let lastNavigationSource = viewModel.coordinator.lastNavigationSource else {
//            return
//        }
//        switch lastNavigationSource {
//            case .lookupPlacesView:
//                if viewModel.draftPlace == nil {
//                    // Back from lookup with no draft => an address may have been edited
//                    Task {
//                        await reloadPlaces()
//                    }
//                }
//            default:
//                print("ignore lastNavigationSource = \(lastNavigationSource)")
//                ()
//        }
    }
    
    private func reloadPlaces() async {
        do {
            try await viewModel.loadPlaces()
        } catch {
            assertionFailure("couldn't reload places")
        }
    }
    
    private func handleAction(_ action: RootView.ActionBus.Action) {
        switch action {
            case .showOnMap:
                viewModel.selectedTab = 0
            case .createOnMap:
                viewModel.selectedTab = 0
                viewModel.showingCreatePlaceMenu.toggle()
            case .reloadMainPlaces:
                Task {
                    try? await viewModel.loadPlaces()
                }
//            case .updateMapAnnotations:
//                Task {
//                    viewModel.updateMapAnnotations()
//                }
            default:
                ()
        }
    }
}

// Create Views
extension PlacesView {
    
    private func createPlaceDetailsSheetView() -> PlaceSheetView {
        guard let selectedPlaceId = viewModel.selectedPlaceId else {
            fatalError("selectedPlaceId undefined")
        }
        guard let index = viewModel.places.firstIndex(where: { $0.id == selectedPlaceId }) else {
            fatalError("couldn't find place with id \(selectedPlaceId)")
        }
        return viewModel.createPlaceSheetView(place: viewModel.places[index],
                                              detent: $viewModel.detailSheetDetent)
    }
}

#if DEBUG
struct MockPlacesView: View {
    @State private var showingSideMenu: Bool = false
    var mock: MockContainer

    var body: some View {
        mock.appContainer.createPlacesView(showingSideMenu: $showingSideMenu)
    }
    
    init() {
        let mock = MockContainer()
        self.mock = mock
    }
}

#Preview {
    MockPlacesView()
        .environment(RootView.ActionBus())
        .environment(AppSettings())
}

#endif

