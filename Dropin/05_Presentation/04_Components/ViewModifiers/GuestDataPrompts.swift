//
//  GuestDataPrompts.swift
//  Dropin
//
//  Created by baptiste sansierra on 10/12/26.
//

import SwiftUI

/// Signed in with guest data pending: "Add places from this device?", its "Don't add" confirmation
/// and the "Export first" share sheet
struct GuestDataPrompts: ViewModifier {

    let service: GuestDataService

    /// Presented alert, follows `service.prompt` with a delay: an alert can't show while another one is dismissed
    @State private var shown: GuestDataService.Prompt?
    @State private var sharing: IdentifiableURL?

    private var isShown: Binding<Bool> {
        Binding {
            shown != nil
        } set: { v in
            if !v { shown = nil }
        }
    }

    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: isShown, presenting: shown) { prompt in
                actions(prompt)
            } message: { prompt in
                message(prompt)
            }
            .sheet(item: $sharing, onDismiss: {
                service.exportURL = nil
                show(service.prompt)
            }) { item in
                ShareSheet(url: item.url) { completed in
                    service.exportFinished(completed: completed)
                }
            }
            .onChange(of: service.prompt, initial: true) { _, prompt in
                // Changed during the share ("exported" wording): shown by the sheet's onDismiss
                guard service.exportURL == nil else { return }
                show(prompt)
            }
            .onChange(of: service.exportURL?.id) {
                guard let url = service.exportURL else { return }
                Task {
                    try? await Task.sleep(for: .seconds(0.35))
                    sharing = url
                }
            }
    }

    // MARK: - Alert content
    private var title: Text {
        switch shown {
            case .add, nil:
                Text("guest_data.add.title")
            case .confirmDiscard(let count, false):
                Text("guest_data.discard.title_\(count)")
            case .confirmDiscard(let count, true):
                Text("guest_data.discard_after_export.title_\(count)")
        }
    }

    @ViewBuilder
    private func actions(_ prompt: GuestDataService.Prompt) -> some View {
        switch prompt {
            case .add:
                Button("guest_data.add.confirm") {
                    Task { await service.addToAccount() }
                }
                Button("guest_data.add.dont_add") {
                    service.askDiscard()
                }
            case .confirmDiscard(_, let exported):
                Button(exported ? LocalizedStringKey("guest_data.discard.export_again") : "guest_data.discard.export_first") {
                    service.exportFirst()
                }
                Button("guest_data.discard.remove", role: .destructive) {
                    service.discard()
                }
                Button("common.cancel", role: .cancel) {
                    service.cancelDiscard()
                }
        }
    }

    @ViewBuilder
    private func message(_ prompt: GuestDataService.Prompt) -> some View {
        switch prompt {
            case .add(let count):
                Text("guest_data.add.body_\(count)")
            case .confirmDiscard(_, false):
                Text("guest_data.discard.body")
            case .confirmDiscard(_, true):
                Text("guest_data.discard_after_export.body")
        }
    }

    // MARK: - Private
    private func show(_ prompt: GuestDataService.Prompt?) {
        guard let prompt else {
            shown = nil
            return
        }
        Task {
            // Let a dismissed alert / sheet go first
            try? await Task.sleep(for: .seconds(0.35))
            shown = prompt
        }
    }
}
