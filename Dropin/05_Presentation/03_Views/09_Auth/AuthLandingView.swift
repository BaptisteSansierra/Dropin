//
//  AuthLandingView.swift
//  Dropin
//
//  Created by baptiste sansierra on 9/12/26.
//
//

import SwiftUI
import AuthenticationServices

//  Root of the auth flow (shown by DropinApp when no session is restored).
//  Hosts the NavigationStack for Sign in (email) / Sign up / Reset password / Verify email.
struct AuthLandingView: View {

    @State private var viewModel: AuthLandingViewModel
    @Environment(\.colorScheme) private var colorScheme

    private let onContinueWithoutAccount: () -> Void

    init(viewModel: AuthLandingViewModel,
         onContinueWithoutAccount: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onContinueWithoutAccount = onContinueWithoutAccount
    }

    var body: some View {
        NavigationStack(path: $viewModel.coordinator.path) {
            VStack(spacing: 0) {
                DropinLogo(variant: .logo)
                    .frame(width: 64, height: 64)
                    .padding(.top, 40)
                
                Spacer(minLength: 36)

                Text("auth_landing.title")
                    .textStyle(.authTitle)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                valuePointsView
                    .padding(.top, 36)
                    .padding(.bottom, 60)

                Spacer()

                actionsView
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 24)
            .background(.backgroundPrimary)
            .navigationDestination(for: AuthNavigationItem.self) { item in
                resolveDestination(item)
            }
        }
    }

    // MARK: - subviews
    private var valuePointsView: some View {
        VStack(alignment: .leading, spacing: 20) {
            valuePointRow(symbol: "mappin.and.ellipse",
                          title: "auth_landing.save.title",
                          subtitle: "auth_landing.save.subtitle")
            valuePointRow(symbol: "tag",
                          title: "auth_landing.organize.title",
                          subtitle: "auth_landing.organize.subtitle")
            valuePointRow(symbol: "lock",
                          title: "auth_landing.private.title",
                          subtitle: "auth_landing.private.subtitle")
        }
    }

    private func valuePointRow(symbol: String,
                               title: LocalizedStringKey,
                               subtitle: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            IconTile(symbol: symbol)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textStyle(.bodySemibold)
                Text(subtitle)
                    .textStyle(.footnote, color: .textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var actionsView: some View {
        VStack(spacing: 12) {
            appleSignInButton
            if let error = viewModel.lastAppleError {
                Text(error)
                    .textStyle(.formFieldError)
                    .multilineTextAlignment(.center)
            }

            SecondaryButton(text: "auth_landing.continue_with_email",
                            systemImage: "envelope",
                            strongStroke: true,
                            action: viewModel.pushSignInEmail)
            .disabled(viewModel.isSubmitting)

            if DropinApp.featureFlags.isGuestModeEnabled {
                guestView
                    .padding(.top, 12)
            }
        }
    }

    private var appleSignInButton: some View {
        SignInWithAppleButton(.signIn) { request in
            viewModel.prepareAppleRequest(request)
        } onCompletion: { result in
            Task { await viewModel.signInWithApple(result) }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: DropinApp.ui.button.height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .disabled(viewModel.isSubmitting)
        .id(colorScheme)
    }

    private var guestView: some View {
        VStack(spacing: 6) {
            TextButton(text: "auth_landing.continue_without_account",
                       foreground: .dropinPrimary,
                       action: onContinueWithoutAccount)
            .disabled(viewModel.isSubmitting)
            Text("auth_landing.guest_caption")
                .textStyle(.caption, color: .textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func resolveDestination(_ item: AuthNavigationItem) -> some View {
        switch item {
            case .signInEmail:
                viewModel.createSignInView()
            case .signUp:
                viewModel.createSignUpView()
            case .resetPassword:
                viewModel.createResetPasswordView()
            case .verifyEmail(let email, let password, let context):
                viewModel.createVerifyEmailView(email: email, password: password, context: context)
            case .newPassword(let email):
                viewModel.createNewPasswordView(email: email)
        }
    }
}

#if DEBUG
struct MockAuthLandingView: View {
    var mock: MockContainer
    var body: some View {
        mock.appContainer.createAuthLandingView(onContinueWithoutAccount: {})
    }
    init() { self.mock = MockContainer() }
}

#Preview {
    MockAuthLandingView()
}
#endif
