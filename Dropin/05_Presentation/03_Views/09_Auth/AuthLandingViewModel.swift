//
//  AuthLandingViewModel.swift
//  Dropin
//
//  Created by baptiste sansierra on 9/12/26.
//

import Foundation
import AuthenticationServices

@MainActor
@Observable class AuthLandingViewModel {

    var isSubmitting: Bool = false
    var lastAppleError: String?

    var coordinator: AuthCoordinator

    @ObservationIgnored private var appContainer: AppContainer
    @ObservationIgnored private var authService: any AuthServiceProtocol
    /// Raw nonce of the pending Apple request, its SHA256 was sent to Apple
    @ObservationIgnored private var appleNonce: String?

    init(appContainer: AppContainer,
         authService: any AuthServiceProtocol,
         coordinator: AuthCoordinator) {
        self.appContainer = appContainer
        self.authService = authService
        self.coordinator = coordinator
    }

    // MARK: - Navigation
    func pushSignInEmail() {
        coordinator.pushSignInEmail()
    }

    // MARK: - UI Child
    func createSignInView() -> SignInView {
        appContainer.createSignInView()
    }

    func createSignUpView() -> SignUpView {
        appContainer.createSignUpView()
    }

    func createResetPasswordView() -> ResetPasswordView {
        appContainer.createResetPasswordView()
    }

    func createVerifyEmailView(email: String, password: String, context: VerifyEmailContext) -> VerifyEmailView {
        appContainer.createVerifyEmailView(email: email, password: password, context: context)
    }

    func createNewPasswordView(email: String) -> NewPasswordView {
        appContainer.createNewPasswordView(email: email)
    }

    // MARK: - Apple signin
    /// Sets the scopes and the hashed nonce, keeps the raw nonce for Supabase
    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = AppleNonce.random()
        appleNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = AppleNonce.sha256(nonce)
    }

    /// Sends the ID token + raw nonce to authService.signInWithApple(idToken:nonce:),
    /// sets the display name from the full name (first sign-in only), ignores a canceled sheet
    func signInWithApple(_ result: Result<ASAuthorization, Error>) async {
        lastAppleError = nil
        guard !isSubmitting else { return }
        let nonce = appleNonce
        appleNonce = nil

        let authorization: ASAuthorization
        switch result {
            case .success(let value):
                authorization = value
            case .failure(let error as ASAuthorizationError) where error.code == .canceled:
                Log.info("AuthLandingViewModel: Apple sign-in canceled")
                return
            case .failure(let error):
                Log.error("AuthLandingViewModel: Apple authorization failed: \(error)")
                lastAppleError = String(localized: "auth.error.apple_signin_failed")
                return
        }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let idToken = String(data: tokenData, encoding: .utf8),
              let nonce else {
            Log.error("AuthLandingViewModel: Apple credential without identity token or nonce")
            lastAppleError = String(localized: "auth.error.apple_signin_failed")
            return
        }

        await completeAppleSignIn(idToken: idToken, nonce: nonce, fullName: credential.fullName)
    }

    /// Second half of `signInWithApple(_:)`, once the Apple credential is unpacked
    /// (internal: `ASAuthorization` can't be built in tests)
    func completeAppleSignIn(idToken: String, nonce: String, fullName: PersonNameComponents?) async {
        lastAppleError = nil
        isSubmitting = true
        defer { isSubmitting = false }
        // Apple only gives the full name on the first sign-in: stashed before signing in,
        // `loadProfile()` runs as soon as the session is set and only uses it if the profile has no name
        let displayName = fullName.map {
            PersonNameComponentsFormatter.localizedString(from: $0, style: .default)
        }
        if let displayName, !displayName.isEmpty {
            appContainer.pendingDisplayName = displayName
        }
        do {
            try await authService.signInWithApple(idToken: idToken, nonce: nonce)
        } catch AuthServiceError.signInTimedOut {
            appContainer.pendingDisplayName = nil
            Log.error("AuthLandingViewModel: Apple sign-in timeout")
            lastAppleError = String(localized: "auth.error.timeout")
        } catch {
            appContainer.pendingDisplayName = nil
            lastAppleError = error.localizedDescription
        }
    }
}
