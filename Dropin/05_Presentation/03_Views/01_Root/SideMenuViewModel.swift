//
//  SideMenuViewModel.swift
//  Dropin
//

import SwiftUI

@MainActor
@Observable class SideMenuViewModel {

    var nPlaces: Int = 0

    /// Binding to the parent's `showingProfile` flag. The header's tap
    /// handler writes through this; RootView owns the source of truth and
    /// attaches the actual `.fullScreenCover(isPresented:)` modifier.
    @ObservationIgnored var showingProfile: Binding<Bool>

    @ObservationIgnored private let profileService: any ProfileServiceProtocol
    @ObservationIgnored private var fetchPlaces: FetchPlaces
    /// Read live (not captured at init): the observed auth state drives the header
    @ObservationIgnored private let isGuestProvider: () -> Bool
    @ObservationIgnored private let onSignIn: () -> Void

    var isGuest: Bool { isGuestProvider() }

    init(profileService: any ProfileServiceProtocol,
         isGuest: @escaping () -> Bool,
         showingProfile: Binding<Bool>,
         onSignIn: @escaping () -> Void,
         fetchPlaces: FetchPlaces) {
        self.profileService = profileService
        self.isGuestProvider = isGuest
        self.showingProfile = showingProfile
        self.onSignIn = onSignIn
        self.fetchPlaces = fetchPlaces
    }

    var profile: Profile? { profileService.profile }
    var displayName: String? { profile?.displayName }
    var email: String? { profile?.email }

    var headerTitle: String {
        if let displayName, !displayName.isEmpty { return displayName }
        return "Undefined Name"
    }

    var headerSubtitle: String {
        if let email, !email.isEmpty { return email }
        return "Undefined email"
    }

    var avatarInitial: String {
        let placeholder = "N/A"
        guard let displayName = displayName else { return placeholder }
        let source = displayName.isEmpty ? placeholder : displayName.initials()
        return source.uppercased()
    }

    func openProfile() {
        showingProfile.wrappedValue = true
    }

    func countPlaces() async {
        do {
            nPlaces = try await fetchPlaces().count
        } catch { /*Silent*/ }        
    }

    /// Guest: back to the auth flow
    func signIn() {
        onSignIn()
    }
}
