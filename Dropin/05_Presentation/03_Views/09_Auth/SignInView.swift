//
//  SignInView.swift
//  Dropin
//
//  Email sign in, pushed from AuthLandingView (which hosts the auth NavigationStack).
//

import SwiftUI

struct SignInView: View {

    private enum Field: Hashable, CaseIterable {
        case email
        case password
    }

    @State private var viewModel: SignInViewModel
    @FocusState private var focusedField: Field?
    
    init(viewModel: SignInViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.backgroundPrimary.ignoresSafeArea()
                .onTapGesture { focusedField = nil }

            ScrollView {
                VStack(spacing: 0) {
                    DropinLogo(variant: .logo)
                        .frame(width: 64, height: 64)
                        .padding(.bottom, 30)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("auth.welcome_back")
                            .textStyle(.authTitle)
                            .lineLimit(nil)
                        Text("auth.signin.subtitle")
                            .textStyle(.body, color: .textSecondary)
                            .lineLimit(nil)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 38)

                    formView
                        .padding(.top, 26)

                    HStack {
                        Spacer()
                        Button("auth.forgot_password") {
                            viewModel.pushResetPassword()
                        }
                        .buttonStyle(.plain)
                        .textStyle(.link)
                    }
                    .padding(.top, 12)

                    MainButton(text: "auth.signin",
                               progress: viewModel.isSubmitting ? .run(color: .backgroundPrimary, replaceContent: true) : .none,
                               action: submitSignIn)
                    .disabled(!viewModel.isFormValid || viewModel.isSubmitting)
                    .padding(.top, 22)

                    if let error = viewModel.lastError {
                        Text(error)
                            .textStyle(.formFieldError)
                            .multilineTextAlignment(.center)
                            .padding(.top, 12)
                    }
                }
                .padding(.horizontal, 32)
                //.padding(.top, 40)
                .padding(.bottom, 90)
            }
            .scrollDismissesKeyboard(.interactively)

            footer
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
                .background(.backgroundPrimary)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .opacity(focusedField == nil ? 1 : 0)
                .allowsHitTesting(focusedField == nil)
                .animation(.easeInOut(duration: 0.2), value: focusedField)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                AuthKeyboardToolbar(focusedField: $focusedField)
            }
        }
    }

    // MARK: - subviews
    private var formView: some View {
        VStack(spacing: 12) {
            AuthTextFieldView(systemImage: "envelope",
                              text: $viewModel.email,
                              placeholder: String(localized: "common.email"),
                              keyboardType: .emailAddress,
                              textContentType: .username,
                              submitLabel: .next,
                              focusedField: $focusedField,
                              equals: .email,
                              onSubmit: { focusedField = .password })

            AuthTextFieldView(systemImage: "lock",
                              text: $viewModel.password,
                              placeholder: String(localized: "auth.password"),
                              isSecure: true,
                              textContentType: .password,
                              submitLabel: .go,
                              focusedField: $focusedField,
                              equals: .password,
                              onSubmit: submitSignIn)
        }
    }
    
    private var footer: some View {
        HStack(spacing: 4) {
            Text("auth.new_to_dropin")
                .textStyle(.body, color: .textSecondary)
            Button("auth.create_account") { viewModel.pushSignUp() }
                .buttonStyle(.plain)
                .textStyle(.link)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - actions

    /// Resigns focus on success, same reasoning as SignUpView's
    /// submitSignUp(): give iOS a clean first-responder resignation to hang
    /// its save/update-password prompt on before the auth-state flip swaps
    /// this whole view out for RootView.
    private func submitSignIn() {
        Task {
            await viewModel.signIn()
            if viewModel.lastError == nil {
                focusedField = nil
            }
        }
    }
}

#if DEBUG
struct MockAuthView: View {
    var mock: MockContainer
    var body: some View {
        NavigationStack {
            mock.appContainer.createSignInView()
        }
    }
    init() { self.mock = MockContainer() }
}

#Preview {
    MockAuthView()
}
#endif
