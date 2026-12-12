//
//  UnifiedView.swift
//  Buses
//
//  Created by 堅書 on 2022/06/12.
//

#if canImport(CoreLocationUI)
import CoreLocationUI
#endif
import CoreLocation
import MapKit
import SwiftUI

struct UnifiedView: View {

    @Environment(\.scenePhase) var scenePhase

    @Environment(NavigationManager.self) var navigationManager
    @Environment(NetworkMonitor.self) var networkMonitor
    @Environment(DataManager.self) var dataManager
    @Environment(FavoritesManager.self) var favorites
    @Environment(LocationManager.self) var locationManager
    @Environment(RegionManager.self) var regionManager
    @Environment(CoordinateManager.self) var coordinateManager
    @Environment(Toaster.self) var toaster

    @Binding var selectedDetent: PresentationDetent

    @State var isInitialLoad: Bool = true
    @State var isNotificationsSheetPresented: Bool = false

    // Search
    @State var searchTerm: String = ""
    @State var previousSearchTerm: String = ""
    @State var searchResults: [BusStop] = []
    @State var mrtSearchResults: [MRTStation] = []
    @FocusState var isSearchFocused: Bool

    // Nearby
    @State var isNearbyBusStopsDetermined: Bool = false
    @State var nearbyBusStops: [BusStop] = []

    // Favorites editing
    @State var isEditing: Bool = false
    @State var isNewPending: Bool = false
    @State var favoriteLocationNewNickname: String = ""
    @State var locationPendingRename: FavoriteLocation?
    @State var renameText: String = ""
    @State var isRenamePending: Bool = false
    @State var locationPendingBusServiceEdit: FavoriteLocation?
    @State var isBusServiceEditPending: Bool = false

    var body: some View {
        @Bindable var navigationManager = navigationManager
        ZStack {
            // Kept loaded while collapsed so that it is as the user left it when the sheet is raised again
            NavigationStack(path: $navigationManager.mainPath) {
                listContent
            }
            .opacity(selectedDetent == .collapsed ? 0.0 : 1.0)
            .allowsHitTesting(selectedDetent != .collapsed)
            if selectedDetent == .collapsed {
                CollapsedSearchBar(action: openSearch)
                    .transition(.opacity)
            }
        }
        .animation(.smooth, value: selectedDetent == .collapsed)
        .onChange(of: selectedDetent) { _, newDetent in
            if newDetent == .collapsed {
                isSearchFocused = false
            }
        }
        // Alerts bring up the keyboard over the sheet, which should not squeeze the list behind them
        .ignoresSafeArea(.keyboard, edges: isNewPending || isRenamePending ? .bottom : [])
        .modifier(FavoriteAlertsModifier(
            isNewPending: $isNewPending,
            favoriteLocationNewNickname: $favoriteLocationNewNickname,
            isRenamePending: $isRenamePending,
            renameText: $renameText,
            locationPendingRename: $locationPendingRename,
            favorites: favorites
        ))
        .task {
            if isInitialLoad {
                await reloadBusStopList()
                isInitialLoad = false
            }
        }
        .onAppear {
            log("Main view appeared.")
            navigationManager.stackDidAppear()
            if !locationManager.isInUsableState() {
                locationManager.requestWhenInUseAuthorization()
            } else {
                reloadNearbyBusStops()
            }
        }
        .onChange(of: searchTerm) { _, _ in
            let searchTermTrimmed = searchTerm.trimmingCharacters(in: .whitespaces)
            if searchTermTrimmed.count > 1 {
                if searchTermTrimmed.contains(previousSearchTerm) {
                    searchResults = searchResults.filter { $0.matches(searchTermTrimmed) }
                    mrtSearchResults = mrtSearchResults.filter { $0.matches(searchTermTrimmed) }
                } else {
                    searchResults = dataManager.busStops.filter { $0.matches(searchTermTrimmed) }
                    mrtSearchResults = (dataManager.mrtNetwork?.stations ?? []).filter { $0.matches(searchTermTrimmed) }
                }
                previousSearchTerm = searchTermTrimmed
            } else {
                searchResults = []
                mrtSearchResults = []
                previousSearchTerm = ""
            }
        }
        .onChange(of: locationManager.authorizationStatus) { _, newValue in
            if let newValue {
                handleLocationAuthorizationChange(newValue)
            }
        }
        .onChange(of: dataManager.busStops) { _, _ in
            if dataManager.busStops.count > 0 {
                log("Bus stop list changed.")
                locationManager.completion = self.reloadNearbyBusStops
                locationManager.updateLocation(usingOnlySignificantChanges: false)
            }
        }
        .onChange(of: dataManager.shouldReloadBusStopList) { _, newValue in
            if newValue {
                Task {
                    await reloadBusStopList(forceServer: true)
                }
            }
        }
        .onChange(of: networkMonitor.isConnected) { _, isConnected in
            handleNetworkChange(isConnected)
        }
        .onChange(of: navigationManager.mainPath.isEmpty) { _, isAtRoot in
            if isAtRoot && isNearbyBusStopsDetermined {
                showNearbyBusStopsOnMap()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhaseChange(newPhase)
        }
        .onChange(of: isNearbyBusStopsDetermined) { _, isDetermined in
            if isDetermined, let scene = ScreenshotScene.current {
                stage(scene)
            }
        }
    }

}
