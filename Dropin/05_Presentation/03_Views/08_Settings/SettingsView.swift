//
//  SettingsView.swift
//  Dropin
//
//  Created by baptiste sansierra on 17/4/26.
//

import SwiftUI

struct SettingsView: View {
    
    // MARK: - State & Bindings
    @State private var viewModel: SettingsViewModel
    @Binding private var showingSideMenu: Bool
    @Environment(AppSettings.self) private var appSettings
    
    // MARK: - private properties
    private let rowHeight: CGFloat = 55
    private let tileSize: CGFloat = 30

    // MARK: - init
    init(viewModel: SettingsViewModel, showingSideMenu: Binding<Bool>) {
        self.viewModel = viewModel
        self._showingSideMenu = showingSideMenu
    }
    
    // MARK: - Body
    var body: some View {
        NavigationStack(path: $viewModel.coordinator.path) {
            ZStack {
                Color.backgroundPrimary
                    .ignoresSafeArea()
                ScrollView {
                    if viewModel.isGuest {
                        guestSection
                            .padding(.top, 15)
                    }
                    mapConfigSection
                        .padding(.top, 15)
                        .padding(.bottom, 15)
                    dataSection
                }
                .padding(.horizontal)
            }
            //.disabled(viewModel.importing)  // FIXME: (DRO-76) this should happen when deleting
            .navigationTitle("common.settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SettingsNavigationItem.self) { item in
                resolveDestination(item)
            }
            .toolbar {
                DropinToolbar.Burger(showingSideMenu: $showingSideMenu)
                
                // FIXME: (DRO-76) this should happen when deleting
                //DropinToolbar.Burger(showingSideMenu: $showingSideMenu,
                //                                     disabled: viewModel.importStatus != nil)
            }
            .sheet(item: $viewModel.exportedTemporaryFile, content: exportSheetContent)
            .overlay(content: deleteDatabaseOverlay)
        }
        .alertError(error: $viewModel.genericError)
        .task {
            await viewModel.countPlaces()
        }
    }
    
    // MARK: - subviews
    private var guestSection: some View {
        VStack(spacing: 0) {
            Text("common.account")
                .textStyle(.formSectionTitle)
                .textCase(.uppercase)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
            GuestCardView(context: .settings,
                          nPlaces: viewModel.nPlaces,
                          action: {
                viewModel.signIn()
            })
        }
    }
    
    private var mapConfigSection: some View {
        VStack(spacing: 0) {
            Text("settings.section.map_config")
                .textStyle(.formSectionTitle)
                .textCase(.uppercase)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
            
            VStack(spacing: 0) {
                @Bindable var appSettings = appSettings
                
                // Map preview
                MapSettingsPreviewView(mapEditMode: $viewModel.mapEditMode)
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
                    .clipShape(UnevenRoundedRectangle(
                        topLeadingRadius: 16,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 16
                    ))
                
                // Pin style row
                settingsRow(icon: "mappin",
                            iconColor: Color(rgba: "588B8B"),
                            title: "settings.pin_style",
                            value: appSettings.mapSettings.pinStyle.displayName,
                            isActive: viewModel.mapEditMode == .style) {
                    viewModel.mapEditMode = viewModel.mapEditMode == .style ? .none : .style
                }
                            .frame(height: rowHeight)
                            .padding(.horizontal)
                
                rowSeparator
                
                // Pin size row
                settingsRow(icon: "ruler",
                            iconColor: Color(rgba: "B08A4E"),
                            title: "settings.pin_size",
                            value: "\(Int(appSettings.mapSettings.pinSize)) pt",
                            isActive: viewModel.mapEditMode == .size) {
                    viewModel.mapEditMode = viewModel.mapEditMode == .size ? .none : .size
                }
                            .frame(height: rowHeight)
                            .padding(.horizontal)
                
                rowSeparator
                
                // Clustering
                HStack(spacing: 12) {
                    IconTile(symbol: "rectangle.3.group",
                             color: Color(rgba: "#6F92C4"),
                             style: .filled,
                             size: tileSize)
                    Text("settings.clustering")
                        .textStyle(.settingTitle)
                    Spacer()
                    Toggle("", isOn: $appSettings.mapSettings.clustering)
                }
                .frame(height: rowHeight)
                .padding(.horizontal)
            }
            .background {
                RoundedRectangle(cornerRadius: 14)
                    .fill(.surface1)
                    .stroke(.hairline)
            }
        }
    }
    
    private var rowSeparator: some View {
        Rectangle()
            .fill(.hairline)
            .frame(height: 1)
            .padding(.leading, 57)
    }
    
    private var dataSection: some View {
        VStack(spacing: 0) {
            Text("settings.section.data")
                .textStyle(.formSectionTitle)
                .textCase(.uppercase)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
            
            VStack(spacing: 0) {
                // Export
                Button {
                    exportData()
                } label: {
                    HStack(spacing: 12) {
                        IconTile(symbol: "square.and.arrow.up",
                                 style: .tinted,
                                 size: tileSize)
                        Text("common.export")
                            .textStyle(.settingTitleAction)
                        Spacer()
                        if viewModel.isExporting {
                            ProgressView().scaleEffect(0.8)
                        }
                    }
                }
                .disabled(viewModel.isExporting)
                .frame(height: rowHeight)
                .padding(.horizontal)
                
                rowSeparator
                
                // Import
                Button {
                    viewModel.presentImport()
                } label: {
                    HStack(spacing: 12) {
                        IconTile(symbol: "square.and.arrow.down",
                                 style: .tinted,
                                 size: tileSize)
                        Text("common.import")
                            .textStyle(.settingTitleAction)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: rowHeight)
                    .padding(.horizontal)
                }
                .accessibilityIdentifier(AccessibilityID.Settings.importButton)
                
                rowSeparator
                
                // Reset
                Button(role: .destructive) {
                    viewModel.showDeleteConfirmation = true
                } label: {
                    HStack(spacing: 12) {
                        IconTile(symbol: "trash",
                                 color: .destructive,
                                 style: .tinted,
                                 size: tileSize)
                        Text("settings.reset_db")
                            .textStyle(.settingTitleAction, color: .destructive)
                        Spacer()
                    }
                    .frame(height: rowHeight)
                    .padding(.horizontal)
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 14)
                    .fill(.surface1)
                    .stroke(.hairline)
            }
        }
    }
    
    private func settingsRow(icon: String,
                             iconColor: Color,
                             title: LocalizedStringKey,
                             value: String,
                             isActive: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconTile(symbol: icon, color: iconColor, style: .filled, size: tileSize)
                Text(title)
                    .textStyle(.settingTitle)
                    .foregroundStyle(.primary)
                Spacer()
                let valueColor: Color = isActive ? .info : .textTertiary
                Text(value)
                    .textStyle(.settingValue, color: valueColor)
                Image(systemName: isActive ? "chevron.up" : "chevron.down")
                    .textStyle(.settingValue, color: valueColor)
            }
        }
        .listRowBackground(isActive ? Color.accentColor.opacity(0.06) : Color(.secondarySystemGroupedBackground))
        .animation(.easeInOut(duration: 0.15), value: isActive)
    }
    
    @ViewBuilder
    private func exportSheetContent(url: IdentifiableURL) -> some View {
        ShareSheet(url: url.url) { complete in
            viewModel.isExporting = false
        }
    }
    
    @ViewBuilder
    private func deleteDatabaseOverlay() -> some View {
        if viewModel.showDeleteConfirmation {
            DeleteConfirmationAlert(isPresented: $viewModel.showDeleteConfirmation) {
                Task {
                    try await viewModel.resetDatabase()
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
            .animation(.spring(response: 0.3), value: viewModel.showDeleteConfirmation)
        }
    }
    
    // MARK: - private methods
    private func exportData() {
        Task {
            await viewModel.export()
        }
    }
    
    @ViewBuilder
    private func resolveDestination(_ item: SettingsNavigationItem) -> some View {
    }
}

#if DEBUG

struct MOCKSettingsView: View {

    @State var mock = MockContainer()
    @State var showingSideMenu = false
    @State private var appSettings: AppSettings
    
    var body: some View {
        mock.appContainer.createSettingsView(showingSideMenu: $showingSideMenu)
            .environment(appSettings)
    }
    
    init() {
        appSettings = AppSettings()
    }
}

#Preview {
    MOCKSettingsView()
}

#endif
