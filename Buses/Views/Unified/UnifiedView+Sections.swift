//
//  MainTabView+Sections.swift
//  Buses
//
//  Created by 堅書 on 2022/06/12.
//

#if canImport(CoreLocationUI)
import CoreLocationUI
#endif
import SwiftUI

extension UnifiedView {

    // MARK: - List Content

    private var isShowingSearchResults: Bool {
        searchTerm.trimmingCharacters(in: .whitespaces).count > 1
    }

    @ViewBuilder var listContent: some View {
        List {
            if isShowingSearchResults {
                searchResultsSection
            } else {
                locationsSection
                nearbySection
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .contentMargins(.top, isShowingSearchResults ? 0.0 : nil, for: .scrollContent)
        .environment(\.editMode, isEditing ? .constant(.active) : .constant(.inactive))
        .navigationDestination(for: ViewPath.self) { viewPath in
            navigationDestinationView(for: viewPath)
        }
        .refreshable {
            log("Reloading data per the request of the user.")
            favorites.reloadData()
            if dataManager.busStops.isEmpty {
                await reloadBusStopList()
            }
            reloadNearbyBusStops()
        }
        .searchable(text: $searchTerm)
        .searchFocused($isSearchFocused)
        .toolbar {
            ToolbarItemGroup(placement: .topBarLeading) {
                Button {
                    isNotificationsSheetPresented = true
                } label: {
                    Image(systemName: "bell")
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !favorites.favoriteLocations.isEmpty {
                    Button {
                        withAnimation {
                            isEditing.toggle()
                        }
                    } label: {
                        Image(systemName: isEditing ? "checkmark" : "pencil")
                    }
                }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    isNewPending = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .toolbar {
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isNotificationsSheetPresented) {
            NotificationsView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isBusServiceEditPending, onDismiss: {
            favorites.reloadData()
        }) {
            FavoriteLocationEditView(locationToEdit: $locationPendingBusServiceEdit)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder func navigationDestinationView(for viewPath: ViewPath) -> some View {
        switch viewPath {
        case .busService(let bus, let locationName, let busStopCode):
            BusServiceView(busService: bus,
                           locationName: locationName,
                           busStopCode: busStopCode,
                           showsAddToLocationButton: true)
        case .busServiceNamed(let serviceNumber, let locationName, let busStopCode):
            BusServiceView(busService: BusService(serviceNo: serviceNumber,
                                                  operator: .unknown),
                           locationName: locationName,
                           busStopCode: busStopCode,
                           showsAddToLocationButton: false)
        case .busStop(let busStop):
            BusStopView(busStop: busStop)
        case .mrtStation(let station):
            MRTStationView(station: station)
        case .fareCalculator:
            MRTFareCalculatorView()
        case .fareCalculatorFrom(let stationID):
            MRTFareCalculatorView(initialOriginID: stationID)
        case .moreLicenses:
            MoreLicensesView()
        }
    }

    // MARK: - Search Results

    @ViewBuilder var searchResultsSection: some View {
        if !mrtSearchResults.isEmpty {
            Section("Search.TrainStations") {
                ForEach(mrtSearchResults) { station in
                    NavigationLink(value: ViewPath.mrtStation(station)) {
                        HStack(spacing: 8.0) {
                            Text(station.name)
                                .font(Font.custom("LTA-Identity", size: 17.0))
                                .foregroundStyle(.primary)
                            Spacer()
                            MRTStationCodeBadges(codes: station.codes, compact: true)
                        }
                    }
                }
            }
        }
        if !searchResults.isEmpty {
            Section("Search.BusStops") {
                ForEach(searchResults, id: \.code) { stop in
                    NavigationLink(value: ViewPath.busStop(stop)) {
                        ListBusStopRow(busStop: .constant(stop))
                    }
                }
            }
        }
    }

    // MARK: - Locations

    @ViewBuilder var locationsSection: some View {
        Section {
            if favorites.favoriteLocations.isEmpty {
                // Kept compact so the Nearby section still shows below it
                VStack(spacing: 4.0) {
                    Text(localized("Favorites.Hint.NoLocations.Title"))
                        .font(.headline)
                    Text(localized("Favorites.Hint.NoLocations"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8.0)
                .listRowBackground(Color.clear)
            } else {
                // Locations are passed directly, as bindings into the array point past its end once a row is deleted
                ForEach(favorites.favoriteLocations, id: \.persistentModelID) { location in
                    locationRow(location: location)
                }
                .onMove(perform: moveLocations)
                .onDelete(perform: deleteLocations)
            }
        } header: {
            Text("TabTitle.Favorites")
        }
    }

    @ViewBuilder func locationRow(location: FavoriteLocation) -> some View {
        VStack(alignment: .leading, spacing: 8.0) {
            HStack {
                Text(location.nickname ?? location.busStopCode ?? "")
                    .font(Font.custom("LTA-Identity", size: 20.0))
                if isEditing {
                    Button {
                        locationPendingRename = location
                        renameText = location.nickname ?? location.busStopCode ?? ""
                        isRenamePending = true
                    } label: {
                        Image(systemName: "pencil")
                            .font(.title3)
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    if !location.usesLiveBusStopData &&
                        !(location.busServices ?? []).isEmpty {
                        Button {
                            locationPendingBusServiceEdit = location
                            isBusServiceEditPending = true
                        } label: {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.title3)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .padding(.horizontal)
            BusServicesCarousel(
                dataDisplayMode: location.usesLiveBusStopData
                    ? .favoriteLocationLiveData
                    : .favoriteLocationCustomData,
                locationName: location.nickname ?? "",
                busStopCode: location.usesLiveBusStopData
                    ? location.busStopCode
                    : nil,
                favoriteLocation: location
            )
        }
        .listRowInsets(EdgeInsets(top: 16.0, leading: 0.0, bottom: 16.0, trailing: 0.0))
    }

    // MARK: - Nearby

    @ViewBuilder var nearbySection: some View {
        Section {
            if dataManager.busStops.count == 0 {
                HStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(.circular)
                    Spacer()
                }
                .listRowBackground(Color.clear)
            } else if !locationManager.isInUsableState() {
                ContentUnavailableView {
                    Label {
                        Text(localized("Nearby.Hint.NoLocation.Title"))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                } description: {
                    Text(localized("Nearby.Hint.NoLocation"))
                } actions: {
#if !os(visionOS)
                    LocationButton {
                        locationManager.updateLocation(usingOnlySignificantChanges: false)
                    }
                    .symbolVariant(.fill)
                    .labelStyle(.titleAndIcon)
                    .foregroundColor(.white)
                    .cornerRadius(100.0)
#endif
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } else if isNearbyBusStopsDetermined && nearbyBusStops.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text(localized("Nearby.Hint.NoBusStops.Title"))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                } description: {
                    Text(localized("Nearby.Hint.NoBusStops"))
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } else {
                ForEach($nearbyBusStops, id: \.hashValue) { $stop in
                    nearbyStopRow(stop: $stop)
                }
            }
        } header: {
            Text("TabTitle.Nearby")
        }
    }

    @ViewBuilder func nearbyStopRow(stop: Binding<BusStop>) -> some View {
        VStack(alignment: .leading, spacing: 8.0) {
            HStack(alignment: .center, spacing: 0.0) {
                Text(stop.wrappedValue.name())
                    .font(Font.custom("LTA-Identity", size: 20.0))
                Spacer()
                if !favorites.favoriteLocations.contains(where: { location in
                    location.busStopCode == stop.wrappedValue.code && location.usesLiveBusStopData
                }) {
                    Button {
                        Task {
                            let isSaved = await favorites.addFavoriteLocation(
                                busStop: stop.wrappedValue,
                                usesLiveBusStopData: true
                            )
                            toaster.showToast(
                                isSaved ? localized("Shared.BusStop.Toast.Favorited",
                                                    replacing: stop.wrappedValue.name())
                                        : localized("Favorites.Error.NotSaved"),
                                type: isSaved ? .checkmark : .exclamation,
                                hidesAutomatically: true
                            )
                        }
                    } label: {
                        Image(systemName: "rectangle.stack.badge.plus")
                            .font(.system(size: 15.0, weight: .medium))
                            .foregroundStyle(Color.primary)
                            .frame(width: 34.0, height: 34.0)
                            .background(Color.primary.opacity(0.12), in: .circle)
                    }
                    .buttonStyle(.borderless)
                }
            }
            // As tall as the button, so rows without one line up with the rest
            .frame(minHeight: 34.0)
            .padding(.horizontal)
            BusServicesCarousel(
                dataDisplayMode: .busStop,
                locationName: stop.wrappedValue.name(),
                busStopCode: stop.wrappedValue.code,
                favoriteLocation: nil
            )
        }
        // The title line is taller than its text to fit the button, so less room is needed above it
        .listRowInsets(EdgeInsets(top: 10.0, leading: 0.0, bottom: 16.0, trailing: 0.0))
    }

}
