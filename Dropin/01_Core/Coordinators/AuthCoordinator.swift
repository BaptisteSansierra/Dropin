//
//  AuthCoordinator.swift
//  Dropin
//

import SwiftUI

@MainActor
@Observable class AuthCoordinator: NavigationCoordinator {

    var path: [AuthNavigationItem] = []

    // MARK: navigation methods
    func pushSignInEmail() {
        path.append(.signInEmail)
    }

    func pushSignUp() {
        path.append(.signUp)
    }

    func pushResetPassword() {
        path.append(.resetPassword)
    }

    func pushVerifyEmail(email: String, password: String, context: VerifyEmailContext) {
        path.append(.verifyEmail(email: email, password: password, context: context))
    }

    func pushNewPassword(email: String) {
        path.append(.newPassword(email: email))
    }

    func pop() {
        _ = path.popLast()
    }

    func popToRoot() {
        path.removeAll()
    }
}

enum AuthNavigationItem: Hashable {
    case signInEmail
    case signUp
    case resetPassword
    case verifyEmail(email: String, password: String, context: VerifyEmailContext)
    case newPassword(email: String)
}
