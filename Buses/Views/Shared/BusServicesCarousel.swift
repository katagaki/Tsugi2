//
//  BusServicesCarousel.swift
//  Buses
//
//  Created by 堅書 on 24/2/23.
//

import SwiftUI

struct BusServicesCarousel: View {

    @Environment(\.scenePhase) var scenePhase
    @Environment(FavoritesManager.self) var favorites

    var dataDisplayMode: DataDisplayMode

    @State var isInitialDataLoaded: Bool = false
    @State var hasLoadingFailed: Bool = false
    @State var busServices: [BusService] = []
    @State private var carouselWidth: CGFloat = 360.0
    var locationName: String
    var busStopCode: String?
    var favoriteLocation: FavoriteLocation?

    private static let visibleItemCount: CGFloat = 4.3
    private static let itemSpacing: CGFloat = 8.0
    private static let horizontalMargin: CGFloat = 16.0

    private var itemWidth: CGFloat {
        let leadingAndGaps = Self.horizontalMargin + floor(Self.visibleItemCount) * Self.itemSpacing
        return max(56.0, (carouselWidth - leadingAndGaps) / Self.visibleItemCount)
    }

    let timer = Timer.publish(every: 10.0, tolerance: 5.0, on: .main, in: .common).autoconnect()

    var fontHackOffset: CGFloat {
        return 2.0
    }

    var body: some View {
        HStack {
            if !isInitialDataLoaded {
                HStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(.circular)
                    Spacer()
                }
            } else if busServices.count > 0 {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Self.itemSpacing) {
                        ForEach(busServices, id: \.hashValue) { bus in
                            NavigationLink(value: viewPath(for: bus)) {
                                VStack(alignment: .center, spacing: 2.0) {
                                    BusNumberPlateView(
                                        serviceNo: bus.serviceNo,
                                        width: itemWidth,
                                        fontSize: 22.0,
                                        cornerRadius: 9.0,
                                        hasOutline: true
                                    )
                                    Group {
                                        Text(bus.nextBus?.estimatedArrivalTimeAsDate()?.arrivalFormat(style: .short) ??
                                             localized("Shared.BusArrival.NotInService"))
                                            .font(.system(size: 15.0))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                        Text(bus.nextBus2?.estimatedArrivalTimeAsDate()?.arrivalFormat() ?? " ")
                                            .font(.system(size: 15.0))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                    }
                                    .offset(y: fontHackOffset)
                                }
                                .frame(minWidth: itemWidth,
                                       maxWidth: itemWidth,
                                       minHeight: 0,
                                       maxHeight: .infinity,
                                       alignment: .center)
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, Self.horizontalMargin, for: .scrollContent)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
                    if newWidth > 0 {
                        carouselWidth = newWidth
                    }
                }
            } else {
                HStack(alignment: .center) {
                    Text(emptyMessage)
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16.0)
            }
        }
        .task {
            await reloadArrivalTimes()
            if !Task.isCancelled {
                isInitialDataLoaded = true
            }
        }
        .onReceive(timer, perform: { _ in
            Task {
                await reloadArrivalTimes()
                log("Arrival time data updated.")
            }
        })
        .onChange(of: scenePhase) { _, newPhase in
            // Timers do not fire in the background, so arrivals are out of date on returning to the app
            if newPhase == .active {
                Task {
                    await reloadArrivalTimes()
                }
            }
        }
        .onChange(of: favorites.updateViewFlag, { _, _ in
            if dataDisplayMode != .busStop {
                log("View update signal received from favorites handler.")
                Task {
                    await reloadArrivalTimes()
                }
            }
        })
    }

    /// Services in a custom location each come from their own bus stop.
    func viewPath(for bus: BusService) -> ViewPath {
        .busService(bus, atLocation: locationName, forBusStopCode: busStopCode ?? bus.busStopCode ?? "")
    }

    var emptyMessage: LocalizedStringKey {
        if dataDisplayMode == .favoriteLocationCustomData && (favoriteLocation?.busServices ?? []).isEmpty {
            return "Favorites.Hint.NoBusServices"
        }
        return hasLoadingFailed ? "Intents.Error.ArrivalsUnavailable" : "Shared.BusStop.BusServices.None"
    }

    func reloadArrivalTimes() async {
        do {
            switch dataDisplayMode {
            case .busStop, .favoriteLocationLiveData:
                log("Reloading arrival times for a bus stop type location or favorite location using live data.")
                busServices = (try await transit.busArrivals(for: busStopCode ?? "").arrivals ?? [])
                    .sorted(by: { lhs, rhs in
                    lhs.serviceNo.toInt() ?? 9999 < rhs.serviceNo.toInt() ?? 9999
                })
            case .favoriteLocationCustomData:
                // A deleted location can still be on screen while its row animates away
                if let favoriteLocation, !favoriteLocation.isDeleted {
                    let favoriteBusServicesSorted = favoriteLocation.sortedBusServices
                    log("Reloading arrival times for a favorite location using custom data.")
                    try await reloadArrivalTimes(for: favoriteLocation,
                                                 favoriteBusServices: favoriteBusServicesSorted)
                }
            }
            hasLoadingFailed = false
        } catch {
            log(error.localizedDescription, level: .error)
            hasLoadingFailed = !Task.isCancelled
        }
    }

    func reloadArrivalTimes(for favoriteLocation: FavoriteLocation,
                            favoriteBusServices: [FavoriteBusService]) async throws {
        var reloadedBusServices: [BusService] = []
        var reloadError: Error?
        // Read up front, as favorites can be deleted while waiting for arrivals
        let services = favoriteBusServices.map { (serviceNo: $0.serviceNo ?? "", busStopCode: $0.busStopCode ?? "") }
        for service in services {
            do {
                if var busService = try await transit.busArrivals(for: service.busStopCode).arrivals?
                    .first(where: { $0.serviceNo == service.serviceNo }) {
                    busService.busStopCode = service.busStopCode
                    reloadedBusServices.append(busService)
                }
            } catch {
                reloadError = error
                if let previousBusService = busServices.first(where: {
                    $0.serviceNo == service.serviceNo && $0.busStopCode == service.busStopCode
                }) {
                    reloadedBusServices.append(previousBusService)
                }
            }
        }
        busServices = reloadedBusServices
        if let reloadError { throw reloadError }
    }

}
