//
//  AuthStatus.swift
//  Dropin
//
//  Observable wrapper exposing a state derived from AuthService.session and
//  an in-flight `restoreSession()` flag. Drives the root-level routing in
//  DropinApp: splash while restoring → AuthLandingView (auth flow) if no session → RootView if signed in or guest.
//

import Foundation

@MainActor
@Observable
final class AuthStatus {

    enum State {
        case loading
        case signedIn(signingOut: Bool)
        case guest
        case signedOut
    }

    /// True while initial `restoreSession()` is in flight. Flipped to false by
    /// the call site (`AppContainer.restoreSession()`) once the restore returns.
    var isRestoring: Bool = true

    /// True while `signout()` is in flight. Flipped to false when done
    var isSigningOut: Bool = false

    /// The user chose "Continue without an account". Persisted, ignored when guest mode is disabled
    var isGuest: Bool {
        didSet { userDefaults.set(isGuest, forKey: DropinApp.userDefaultsKeys.guestMode) }
    }

    @ObservationIgnored private let authService: any AuthServiceProtocol
    @ObservationIgnored private let userDefaults: UserDefaults

    init(authService: any AuthServiceProtocol, userDefaults: UserDefaults = .standard) {
        self.authService = authService
        self.userDefaults = userDefaults
        self.isGuest = DropinApp.featureFlags.isGuestModeEnabled
            && userDefaults.bool(forKey: DropinApp.userDefaultsKeys.guestMode)
    }

    /// Derived: the access to both `isRestoring` and `authService.session`
    /// registers observation, so consumers re-render on either change.
    var state: State {
        if isRestoring {
            Log.debug("AuthStatus is loading")
            return .loading
        }
        var s: State
        //if failedOffline {
        //    s = .offlineSignedIn(signingOut: isSigningOut)
        //} else
        if authService.session != nil {
            s = .signedIn(signingOut: isSigningOut)
        } else if isGuest {
            s = .guest
        } else {
            s = .signedOut
        }
        Log.debug("AuthStatus is \(s)")
        return s
    }
}
