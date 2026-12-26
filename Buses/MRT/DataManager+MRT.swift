import Foundation

extension DataManager {

    var isMRTDataLoaded: Bool {
        mrtNetwork != nil && mrtFareTable != nil
    }

    /// Loads MRT network and fare tables from cache, refreshing from live sources when missing, stale, or forced.
    /// A forced refresh that fails still throws after falling back to the cache.
    func reloadMRTData(forceServer: Bool = false) async throws {
        if !forceServer && isMRTDataLoaded {
            return
        }
        isMRTDataLoading = true
        defer { isMRTDataLoading = false }

        let cachedNetwork = TransitCache.load(MRTNetwork.self, from: .mrtNetwork)
        let cachedFares = TransitCache.load(MRTFareTable.self, from: .mrtFares)

        if !forceServer,
           let cachedNetwork, !cachedNetwork.isStale,
           let cachedFares, !cachedFares.isStale {
            mrtNetwork = cachedNetwork.value
            mrtFareTable = cachedFares.value
            mrtUpdatedAt = min(cachedNetwork.updatedAt, cachedFares.updatedAt)
            log("Loaded MRT network (\(cachedNetwork.value.stations.count) stations) and fare table from cache.")
            return
        }

        do {
            async let fetchedNetwork = MRTDataService.fetchNetwork()
            async let fetchedFares = MRTDataService.fetchFareTable()
            let (network, fares) = try await (fetchedNetwork, fetchedFares)
            TransitCache.store(network, as: .mrtNetwork)
            TransitCache.store(fares, as: .mrtFares)
            mrtNetwork = network
            mrtFareTable = fares
            mrtUpdatedAt = Date.now
            log("Refreshed MRT network (\(network.stations.count) stations) and fare table from live sources.")
        } catch {
            guard let cachedNetwork, let cachedFares else { throw error }
            mrtNetwork = cachedNetwork.value
            mrtFareTable = cachedFares.value
            mrtUpdatedAt = min(cachedNetwork.updatedAt, cachedFares.updatedAt)
            log("Could not refresh MRT data, using cached copy: \(error.localizedDescription)", level: .error)
            if forceServer { throw error }
        }
    }
}
