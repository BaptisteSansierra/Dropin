//
//  CameraPickerView.swift
//  Dropin
//
//  Created by baptiste sansierra on 7/12/26.
//

import AVFoundation
import SwiftUI

/// Camera full screen content: the camera picker, plus a popup to open Settings when camera access isn't allowed
struct CameraPickerView: View {

    // MARK: - State & Bindings
    @State private var showingAuthAlert = false

    // MARK: - Dependencies
    @Environment(\.dismiss) private var dismiss

    // MARK: - Private properties
    private let onCapture: (UIImage) -> Void

    // MARK: - Init
    init(onCapture: @escaping (UIImage) -> Void) {
        self.onCapture = onCapture
    }

    // MARK: - Body
    var body: some View {
        // Shown whatever the authorization: without access it displays its own "no access" screen,
        // a better background for the popup than a black one
        CameraPickerRepresentable(onCapture: onCapture)
            .task {
                await checkAuthorization()
            }
            .alert("common.camera_auth_missing", isPresented: $showingAuthAlert) {
                Button("common.open_settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    dismiss()
                }
                Button("common.cancel", role: .cancel) {
                    dismiss()
                }
            } message: {
                Text("common.camera_auth_required")
            }
    }

    // MARK: - Private methods
    private func checkAuthorization() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                return
            case .notDetermined:
                // The picker shows the system prompt itself, this only gets the user's answer
                guard await !AVCaptureDevice.requestAccess(for: .video) else { return }
                showingAuthAlert = true
            case .denied, .restricted:
                showingAuthAlert = true
            @unknown default:
                showingAuthAlert = true
        }
    }
}
