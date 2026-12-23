//
//  PlacesViewModel.swift
//  Dropin
//
//  Created by baptiste sansierra on 3/10/25.
//

import Foundation
import SwiftUI
import CoreLocation
import MapKit

@MainActor
@Observable class PlacesViewModel {
    
    // MARK: - Observed properties
    var coordinator: PlaceCoordinator
    private(set) var places: [PlaceUIModel] = [] {
        didSet { refreshFilteredPlaces() }
    }
    /*private(set)*/ var mapReloadGen: Int = 0    // bumps after each significant reload

    /// A draft place is created before being stored or discarded
    var draftPlace: PlaceUIModel? = nil
    /// A draft place created from an Apple POI may have an Apple category, used to suggest a category
    private(set) var draftPlacePoiCategory: MKPointOfInterestCategory? = nil
    /// A draft place created from an Apple POI may have a color, used to suggest a category
    private(set) var draftPlacePoiColor: Color? = nil

    private(set) var syncStatus: SyncStatus
    private(set) var reachabilityService: any ReachabilityServiceProtocol
    private(set) var importsEventProvider: any ImportsEventProvider

    /// Filter active places (aka not deleted)
    private(set) var activePlaces: [PlaceUIModel] = []

    /// Places filtered with `currentFilter`
    private(set) var filteredPlaces: [PlaceUIModel] = []

    /// Places filtered with `currentFilter` ans sorted with `sortPolicy`
    private(set) var sortedPlaces: [PlaceUIModel] = []

    /// Moves under this distance don't re-sort the list
    private static let resortDistance: CLLocationDistance = 30
    
    /// User position for the latest sort
    @ObservationIgnored private var sortedFrom: CLLocationCoordinate2D?

    /*
    /// Filter active places (aka not deleted)
    var activePlaces: [PlaceUIModel] {
        return places.filter({ $0.isActive })
    }

    /// Places filtered with `currentFilter`
    var filteredPlaces: [PlaceUIModel] {
        guard let filter = currentFilter else { return places }
        return filter.apply(places)
    }

    /// Places filtered with `currentFilter` ans sorted with `sortPolicy`
    var sortedPlaces: [PlaceUIModel] {
        sortPolicy.apply(filteredPlaces, userPosition: locationManager.lastKnownLocation)
    }
     */
    
    /// Filter applied on map & list
    var currentFilter: PlaceFilter? {
        didSet { refreshFilteredPlaces() }
    }

    /// Sorting policy applied on list
    var sortPolicy: PlaceSortPolicy = .distance {
       didSet { refreshSortedPlaces() }
    }

    /// show/hide the filter view
    var showingFilter: Bool = false
    
    /// show/hide the 'create new place' menu
    var showingCreatePlaceMenu: Bool = false

    /// Should be set to true when showing sidebar / presenting add place menu / ...
    var isPresenting: Bool = false

    /// Current selected place id
    var selectedPlaceId: UUID?

    /// Current place detail sheet detent
    var detailSheetDetent: PresentationDetent = .medium

    var navBarHeight: CGFloat = 0
    
    /// Selected tab: 0=map, 1=list
    var selectedTab: Int = 0

    /// Location access not granted alert toggle
    var showAuthLocAlert = false

    /// show/hide the one-time get started card (new account with no place)
    var showingGetStarted = false

    private(set) var locationManager: LocationManager
    
    /// First word of the display name, for the get started title
    var firstName: String? {
        appContainer.currentDisplayName?
            .split(separator: " ")
            .first
            .map(String.init)
    }

    /// Guest mode: local data only, no sync
    var isGuest: Bool { appContainer.isGuest }

    // MARK: un-tracked properties
    @ObservationIgnored private var appContainer: AppContainer
    @ObservationIgnored private var fetchPlaces: FetchPlaces
    @ObservationIgnored private var placeSources: [Place] = [Place]()

    // MARK: init
    init(_ appContainer: AppContainer,
         coordinator: PlaceCoordinator,
         locationManager: LocationManager,
         fetchPlaces: FetchPlaces,
         syncStatus: SyncStatus,
         reachabilityService: any ReachabilityServiceProtocol,
         importsEventProvider: any ImportsEventProvider) {
        self.appContainer = appContainer
        self.coordinator = coordinator
        self.locationManager = locationManager
        self.fetchPlaces = fetchPlaces
        self.syncStatus = syncStatus
        self.reachabilityService = reachabilityService
        self.importsEventProvider = importsEventProvider
    }

    // MARK: actions
    func updateMapAnnotations() {
        mapReloadGen &+= 1   // force the MKMap annotations update
    }

    /// The user's position changed: re-sort only for a distance sort, and once far enough from the last one
    func userMoved(to position: CLLocationCoordinate2D?) {
        guard sortPolicy == .distance, let position else { return }
        if let sortedFrom, sortedFrom.distance(to: position) < Self.resortDistance { return }
        refreshSortedPlaces()
    }

    /// Shows the get started card if the user has no place and never saw it.
    /// Signed in: call after a successful sync only, before the first pull an existing account has no local place.
    /// Guest: call once places are loaded
    func showGetStartedIfNeeded() {
        // Guest data waiting: it's imported or the user is asked about it
        guard !showingGetStarted,
              !appContainer.hasPendingGuestData,
              activePlaces.isEmpty,
              let key = getStartedShownKey,
              !UserDefaults.standard.bool(forKey: key) else { return }
        showingGetStarted = true
    }

    /// The card is never shown again for this user once a choice is picked (even if the import is cancelled)
    func completeGetStarted(import: Bool) {
        if let key = getStartedShownKey {
            UserDefaults.standard.set(true, forKey: key)
        }
        showingGetStarted = false
        guard `import` else { return }
        Task {
            // Let the card dismiss animation end first
            try? await Task.sleep(for: .seconds(0.35))
            appContainer.importPresenter.presentBrowse()
        }
    }

    // MARK: UI Child
    func createPlacesMapView(navBarHeight: CGFloat) -> PlacesMapView {
        let bindingSelectedPlaceId = Binding<UUID?> {
            self.selectedPlaceId
        } set: { newValue in
            self.selectedPlaceId = newValue
        }
        let bindingShowingCreatePlaceMenu = Binding<Bool>(
            get: {
                return self.showingCreatePlaceMenu
            }, set: { value in
                self.showingCreatePlaceMenu = value
            })
        let bindingIsPresenting = Binding<Bool>(
            get: {
                return self.isPresenting
            }, set: { value in
                self.isPresenting = value
            })
        let bindingDraftPlace = Binding<PlaceUIModel?>(
            get: {
                return self.draftPlace
            }, set: { value in
                self.draftPlace = value
            })
        let bindingDraftPlacePoiCategory = Binding<MKPointOfInterestCategory?>(
            get: {
                return self.draftPlacePoiCategory
            }, set: { value in
                self.draftPlacePoiCategory = value
            })
        let bindingDraftPlacePoiColor = Binding<Color?>(
            get: {
                return self.draftPlacePoiColor
            }, set: { value in
                self.draftPlacePoiColor = value
            })
        let bindingFilter = Binding<PlaceFilter?> {
            self.currentFilter
        } set: { newValue in
            self.currentFilter = newValue
        }
        return appContainer.createPlacesMapView(places: { self.filteredPlaces },
                                                allPlacesCount: activePlaces.count,
                                                draftPlace: bindingDraftPlace,
                                                draftPlacePoiCategory: bindingDraftPlacePoiCategory,
                                                draftPlacePoiColor: bindingDraftPlacePoiColor,
                                                selectedPlaceId: bindingSelectedPlaceId,
                                                filter: bindingFilter,
                                                isParentPresenting: bindingIsPresenting,
                                                showingCreatePlaceMenu: bindingShowingCreatePlaceMenu,
                                                mapReloadGen: mapReloadGen,
                                                navBarHeight: navBarHeight,
                                                isActiveTab: selectedTab == 0)
    }
    
    func createPlacesListView() -> PlacesListView {
        let bindingSelectedPlaceId = Binding<UUID?> {
            self.selectedPlaceId
        } set: { newValue in
            self.selectedPlaceId = newValue
        }
        let bindingFilter = Binding<PlaceFilter?> {
            self.currentFilter
        } set: { newValue in
            self.currentFilter = newValue
        }
        let bindingIsPresenting = Binding<Bool>(
        get: {
            return self.isPresenting
        }, set: { value in
            self.isPresenting = value
        })
        return appContainer.createPlacesListView(places: sortedPlaces,
                                                 allPlacesCount: activePlaces.count,
                                                 selectedPlaceId: bindingSelectedPlaceId,
                                                 filter: bindingFilter,
                                                 isParentPresenting: bindingIsPresenting)
    }

    func createPlaceSheetView(place: PlaceUIModel, detent: Binding<PresentationDetent>) -> PlaceSheetView {
        // Display the "Show on map" button only if view is presented from list
        let mapAction = {
            self.selectedTab = 0
            self.selectedPlaceId = place.id
        }
        return appContainer.createPlaceSheetView(place: place,
                                                 mapAction: selectedTab == 1 ? mapAction : nil,
                                                 detent: detent)
    }

    func createPlaceEditView(place: PlaceUIModel) -> PlaceEditView {
        return appContainer.createPlaceEditView(place: place)
    }
    
    func createLookupPlacesView(place: PlaceUIModel) -> LookupPlacesView {
        return appContainer.createLookupPlacesView(editedPlace: place) { item in
            // Apply change on the existing place
            // This VM is not in charge of propagating to database (PlaceEditView is in charge)
            place.address = item.address
            place.coordinates = item.coordinates
            // And pop address lookup view
            self.coordinator.pop()
            #if DEBUG
            // Check the navigation path is correct
            guard let lastNavItem = self.coordinator.path.last else {
                assertionFailure("Empty navigation path")
                return
            }
            switch lastNavItem {
                case .placeEditView: ()
                default: assertionFailure("Unexpected navigation path, '.placeEditView' is supposed to be last")
            }
            #endif
        }
    }

    func createLookupPlacesView() -> LookupPlacesView {
        return appContainer.createLookupPlacesView { item in
            // Create a draftPlace from picked item
            if let mapItemID = item.mapItem.identifier {
                self.draftPlace = PlaceUIModel(name: item.mapItem.name,
                                               coordinates: item.coordinates,
                                               address: item.address,
                                               applePlaceID: mapItemID.rawValue)
                if let poiCategory = item.mapItem.pointOfInterestCategory {
                    self.draftPlacePoiCategory = poiCategory
                    if let tint = poiCategory.tint {
                        self.draftPlacePoiColor = tint
                    } else {
                        self.draftPlacePoiColor = Color.random()
                    }
                }
            } else {
                self.draftPlace = PlaceUIModel(name: item.mapItem.name,
                                               coordinates: item.coordinates,
                                               address: item.address)
            }
            // Pop to root
            self.coordinator.popToRoot()
        }
    }

    func createPlaceCreateView() -> PlaceCreateView {
        guard let draftPlace = draftPlace else {
            fatalError("undefined draftPlace")
        }
        return appContainer.createPlaceCreateView(place: draftPlace)
    }
    
    func createPlaceFilterView() -> PlaceFilterView {
        let filterBinding = Binding<PlaceFilter?> {
            self.currentFilter
        } set: { value in
            self.currentFilter = value
        }
        return appContainer.createPlaceFilterView(filter: filterBinding)
    }

    // MARK: Use cases
    func loadPlaces() async throws {
        let newPlaces = try await fetchPlaces()
        let newPlacesUI = newPlaces.map { PlaceMapper.toUI($0) }
        
        // loadPlaces() gets called from several independent triggers (view appear, sync completion, place edit/create)
        // that could be costly to update pins each time. Only do it if necessary
        let oldSignature = Set(placeSources.map { "\($0.id)-\($0.updatedAt)" })
        let newSignature = Set(newPlaces.map { "\($0.id)-\($0.updatedAt)" })

        guard oldSignature != newSignature else {
            // NOTE: an update on category or tags color/icon would not be detected here
            // Not an issue at the moment as it's not editable from the place section currently
            return
        }
        places = newPlacesUI
        updateMapAnnotations()
        placeSources = newPlaces
    }
    
    // MARK: - private methods
    private func refreshFilteredPlaces() {
        activePlaces = places.filter { $0.isActive }
        filteredPlaces = currentFilter.map { $0.apply(places) } ?? places
        refreshSortedPlaces()
    }

    private func refreshSortedPlaces() {
        let position = locationManager.lastKnownLocation
        sortedPlaces = sortPolicy.apply(filteredPlaces, userPosition: position)
        sortedFrom = position
    }
        
    private var getStartedShownKey: String? {
        let prefix = DropinApp.userDefaultsKeys.getStartedShownPrefix
        if isGuest { return "\(prefix).guest" }
        return appContainer.currentUserId.map { "\(prefix).\($0.uuidString)" }
    }
}
