//
//  SideMenuView.swift
//  Dropin
//
//  Created by baptiste sansierra on 2/8/25.
//

import SwiftUI

struct SideMenuView: View {

    // MARK: - States & Bindings
    @State private var viewModel: SideMenuViewModel
    @Binding private var showingSideMenu: Bool
    @Binding private var currentSideMenuContext: SideMenuContext
    @State private var logoVariant: DropinLogo.Variant = .logo

    // MARK: - private properties
    private var appVersion: String = ""
    private var appBuild: String = ""
    private var edgeTransition: AnyTransition = .move(edge: .leading)

    // MARK: - init
    init(viewModel: SideMenuViewModel,
         showingSideMenu: Binding<Bool>,
         currentSideMenuContext: Binding<SideMenuContext>) {
        self.viewModel = viewModel
        self._showingSideMenu = showingSideMenu
        self._currentSideMenuContext = currentSideMenuContext
        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            appVersion = version
        }
        if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
            appBuild = build
        }
    }
    
    // MARK: - Body
    var body: some View {
        ZStack(alignment: .bottom) {
            if showingSideMenu {
                Color.overlayAlphaLayer
                    .ignoresSafeArea()
                    .onTapGesture {
                        showingSideMenu = false
                    }
                HStack {
                    ZStack{
                        Rectangle()
                            .fill(.backgroundPrimary)
                            .frame(minWidth: 300, maxWidth: 340)
                            .ignoresSafeArea()
                            .shadow(color: .textPrimary, radius: 5, x: 0, y: 3)
                        content
                            .frame(minWidth: 300, maxWidth: 340)
                            .background(.backgroundPrimary)
                            .ignoresSafeArea(edges: [.bottom])
                    }
                    .background(.clear)
                    Spacer()
                }
                .background(.clear)
                .transition(edgeTransition)
            }
        }
        .task {
            await viewModel.countPlaces()
        }
        .gesture(leftSwipeGesture)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(.easeInOut, value: showingSideMenu)
    }
    
    // MARK: - Subviews
    var content: some View {
        VStack(spacing: 0) {
            Group {
                if viewModel.isGuest {
                    guestHeaderCardView
                } else {
                    headerCardView
                }
            }
            .padding(.top, 15)
            .padding(.bottom, 30)
            .padding(.horizontal, 15)
            sectionsView
            Spacer()
            footerView
        }
    }
        
    private var headerCardView: some View {
        HStack(alignment: .center, spacing: 16) {
            ProfileBadgeView(initials: viewModel.avatarInitial,
                             style: .small,
                             bgColor: .dropinPrimary,
                             fgColor: .backgroundPrimary,
                             stroke: .white)
            .padding(.leading, 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: viewModel.headerTitle)
                    .textStyle(.sidebarTitle, color: .textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.2)
                Text(verbatim: viewModel.headerSubtitle)
                    .textStyle(.sidebarSubtitle, color: .textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.2)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .textStyle(.sidebarSubtitle, color: .textTertiary)
                .padding(.trailing, 10)
        }
        .padding(.vertical, 20)
        .background {
            RoundedRectangle(cornerRadius: 15)
                .fill(.surface1)
                .stroke(.hairline)
                .shadow(color: .textPrimary.opacity(0.08), radius: 10, x: 0, y: 8)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            showingSideMenu = false
            viewModel.openProfile()
        }
    }
    
    /// Guest mode: no profile, tap to sign in
    private var guestHeaderCardView: some View {
        GuestCardView(context: .sideMenu, nPlaces: viewModel.nPlaces) {
            showingSideMenu = false
            viewModel.signIn()
        }
    }

    private var sectionsView: some View {
        VStack(spacing: 0) {
            let rowHeight: CGFloat = 50
            SideMenuItemView(label: "common.places",
                             systemImage: "globe.europe.africa",
                             selectedSystemImage: "globe.europe.africa.fill",
                             context: .main,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .accessibilityIdentifier(AccessibilityID.Sidebar.places)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            
            SideMenuItemView(label: "common.categories",
                             systemImage: "square.grid.2x2",
                             selectedSystemImage: "square.grid.2x2.fill",
                             context: .categories,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .accessibilityIdentifier(AccessibilityID.Sidebar.categories)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            
            SideMenuItemView(label: "common.tags",
                             systemImage: "tag",
                             selectedSystemImage: "tag.fill",
                             context: .tags,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .accessibilityIdentifier(AccessibilityID.Sidebar.tags)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            
            #if false
            // disabled sections
            Divider()
                .padding(.vertical, 5)
            
            SideMenuItemView(label: "common.favorites",
                             systemImage: "star",
                             context: .toBeImplemnented,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            SideMenuItemView(label: "common.recents",
                             systemImage: "clock",
                             context: .toBeImplemnented,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            #endif
            
            Divider()
                .padding(.vertical, 5)
            
            SideMenuItemView(label: "common.settings",
                             systemImage: "slider.horizontal.3",
                             selectedSystemImage: "slider.horizontal.3",
                             context: .settings,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .accessibilityIdentifier(AccessibilityID.Sidebar.settings)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            
            SideMenuItemView(label: "common.about",
                             systemImage: "info.circle",
                             selectedSystemImage: "info.circle.fill",
                             context: .about,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            #if false
            // disabled sections
            SideMenuItemView(label: "common.reportproblem",
                             systemImage: "exclamationmark.triangle",
                             context: .toBeImplemnented,
                             showingSideMenu: $showingSideMenu,
                             currentSideMenuContext: $currentSideMenuContext)
            .frame(height: rowHeight)
            .padding(.bottom, 0)
            #endif
        }
    }
    
    private var footerView: some View {
        VStack(spacing: 0) {
            Rectangle()
                .foregroundStyle(.dropinPrimary)
                .frame(height: 0.5)
            
            DropinLogo(variant: logoVariant,
                       lineWidthMuliplier: 1.5,
                       pinSizeMuliplier: 1.5)
                .frame(width: 25, height: 25)
                .padding(.top, 10)
                .padding(.bottom, 0)
                .onTapGesture {
                    logoVariant = DropinLogo.Variant.random(excluded: logoVariant)
                }
            
            Text("developed_by \(DropinApp.strings.developer)")
                .font(.captionRegular)
                .padding(.top, 10)
                .padding(.bottom, 10)
            
            Text(verbatim: "v\(appVersion)(\(appBuild))")
                .font(.caption2Light)
                .padding(.bottom, 20)
        }
    }
    
    // MARK: - Gestures
    private var leftSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .global).onEnded { value in
            let horizontalAmount = value.translation.width
            let verticalAmount = value.translation.height
            guard abs(horizontalAmount) > abs(verticalAmount) && horizontalAmount < 0 else { return }
            showingSideMenu = false
        }
    }
}

#if DEBUG

struct MockSideMenuView: View {
    @State var showingSideMenu: Bool
    @State var sideMenuContext: SideMenuContext
    @State var showingProfile: Bool = false
    var mock: MockContainer

    var body: some View {
        ZStack {
            VStack {
                Spacer()
                Button {
                    self.showingSideMenu.toggle()
                } label: {
                    Text("TOGGLE")
                }
                Spacer()
            }
            mock.appContainer.createSideMenuView(showingSideMenu: $showingSideMenu,
                                                 currentSideMenuContext: $sideMenuContext,
                                                 showingProfile: $showingProfile)
        }
        .task {
            // Show menu
            self.showingSideMenu = true
        }
        .fullScreenCover(isPresented: $showingProfile) {
            Text("User profile")
        }
    }

    init() {
        self.showingSideMenu = false
        self.sideMenuContext = .main
        self.mock = MockContainer(empty: true, guest: true)
    }
}

#Preview {
    MockSideMenuView()
}

#endif
