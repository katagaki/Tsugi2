//
//  DataManager.swift
//  Buses
//
//  Created by 堅書 on 15/4/23.
//

import Foundation
import SwiftUI

@MainActor
@Observable
class DataManager {

    var busStops: [BusStop] = []

    var busRouteList: BusRouteList = BusRouteList()
    var isBusRouteListLoaded: Bool = false

    var busRoutePolylines: [BusRoutePolyline] = []
    var isBusRoutePolylinesLoaded: Bool = false

    var mrtNetwork: MRTNetwork?
    var mrtFareTable: MRTFareTable?
    var mrtUpdatedAt: Date?
    var isMRTDataLoading: Bool = false
    var showsMRTOnMap: Bool = true
    var selectedMRTStation: MRTStation?
    var mrtFocusStation: MRTStation?
    @ObservationIgnored lazy var mrtDistanceData: MRTDistanceData = MRTDataService.loadBundledDistances()

    func busStop(code: String) -> BusStop? {
        return busStops.first { busStop in
            busStop.code == code
        }
    }

    func busRoute(for serviceNo: String, direction: BusRouteDirection) -> [BusRoutePoint] {
        var filteredBusRoutePoints: [BusRoutePoint]
        filteredBusRoutePoints = busRouteList.busRoutePoints.filter { point in
            point.serviceNo == serviceNo && point.direction == direction
        }
        if filteredBusRoutePoints.count == 0 {
            filteredBusRoutePoints = busRouteList.busRoutePoints.filter { point in
                point.serviceNo == serviceNo
            }
        }
        filteredBusRoutePoints.sort { lhs, rhs in
            lhs.stopSequence < rhs.stopSequence
        }
        return filteredBusRoutePoints
    }

    func busRoutePolyline(for serviceNo: String, direction: BusRouteDirection) -> String {
        if let busRoutePolyline = busRoutePolylines.first(where: { $0.serviceNo == serviceNo }),
           busRoutePolyline.encodedPolylines.indices.contains(direction.rawValue - 1) {
            return busRoutePolyline.encodedPolylines[direction.rawValue - 1]
        }
        return ""
    }

    /// Loads bus stops from the cache, going to the server when the cache is missing or stale.
    /// A stale cache is still used when the server cannot be reached.
    func reloadBusStopList() async throws {
        let cached = TransitCache.load([BusStop].self, from: .busStops)
        // Bus stops cached without full names came from when restoring them was a setting
        if let cached, !cached.isStale, cached.value.first?.originalDescription != nil {
            busStops = cached.value
            log("Loaded \(cached.value.count) bus stop(s) from cache.")
        } else {
            do {
                busStops = try await BusStopDirectory.fetch()
                log("Reloaded \(busStops.count) bus stop(s) from server.")
            } catch {
                guard let cached else { throw error }
                busStops = cached.value
                log("Could not refresh bus stops, using cache from \(cached.updatedAt).", level: .error)
            }
        }
    }

    func reloadBusRoutes() async throws {
        guard !isBusRouteListLoaded else { return }
        let cached = TransitCache.load(BusRouteList.self, from: .busRoutes)
        if let cached, !cached.isStale {
            busRouteList = cached.value
        } else {
            do {
                let busRouteListFetched = try await transit.busRoutes()
                TransitCache.store(busRouteListFetched, as: .busRoutes)
                busRouteList = busRouteListFetched
            } catch {
                guard let cached else { throw error }
                busRouteList = cached.value
            }
        }
        isBusRouteListLoaded = true
    }

    func reloadBusRoutePolylines() async throws {
        guard !isBusRoutePolylinesLoaded else { return }
        let cached = TransitCache.load([BusRoutePolyline].self, from: .busRoutePolylines)
        if let cached, !cached.isStale {
            busRoutePolylines = cached.value
        } else {
            do {
                let busRoutePolylinesFetched = try await transit.busRoutePolylines()
                TransitCache.store(busRoutePolylinesFetched, as: .busRoutePolylines)
                busRoutePolylines = busRoutePolylinesFetched
            } catch {
                guard let cached else { throw error }
                busRoutePolylines = cached.value
            }
        }
        isBusRoutePolylinesLoaded = true
    }

}
