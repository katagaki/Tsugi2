import CoreLocation
import Foundation

struct MRTRouteLeg: Identifiable, Hashable {
    let id: String
    let linePrefix: String
    let lineName: String
    let stations: [MRTStation]

    var stopCount: Int {
        max(0, stations.count - 1)
    }
}

struct MRTFareResult {
    let origin: MRTStation
    let destination: MRTStation
    let path: [MRTStation]
    let legs: [MRTRouteLeg]
    let exactDistanceKm: Double
    let roundedDistanceTenthsKm: Int
    let faresByCardType: [MRTCardType: (regular: Int, earlyBird: Int)]
    let isExceptionPair: Bool
    let usesEstimatedLink: Bool

    var formattedDistance: String {
        String(format: "%.1f km", Double(roundedDistanceTenthsKm) / 10.0)
    }

    var stopCount: Int {
        max(0, path.count - 1)
    }

    func fareCents(for cardType: MRTCardType, timeBand: MRTTimeBand) -> Int? {
        guard let pair = faresByCardType[cardType] else { return nil }
        return timeBand == .before745am ? pair.earlyBird : pair.regular
    }

    static func formatCents(_ cents: Int) -> String {
        String(format: "$%.2f", Double(cents) / 100.0)
    }
}

struct MRTFareEngine {

    private struct Edge {
        let toIndex: Int
        let km: Double
        let isEstimated: Bool
    }

    private let stations: [MRTStation]
    private let indexByID: [String: Int]
    private let adjacency: [[Edge]]
    private let exceptionMap: [String: Int]

    init(stations: [MRTStation], distanceData: MRTDistanceData) {
        self.stations = stations
        var idxMap: [String: Int] = [:]
        for (i, station) in stations.enumerated() {
            idxMap[station.id] = i
        }
        self.indexByID = idxMap

        var linkMap: [String: Double] = [:]
        for link in distanceData.links {
            linkMap[Self.pairKey(link.from, link.to)] = link.km
        }

        var excMap: [String: Int] = [:]
        for exc in distanceData.exceptions {
            excMap[Self.pairKey(exc.from, exc.to)] = exc.adjustmentCents
        }
        self.exceptionMap = excMap

        // Group stations by line prefix and station number
        var byPrefix: [String: [(number: Int, index: Int)]] = [:]
        for (i, station) in stations.enumerated() {
            for code in station.codes {
                let prefix = MRTLineStyle.prefix(of: code)
                let number = MRTLineStyle.number(of: code)
                byPrefix[prefix, default: []].append((number, i))
            }
        }
        for key in byPrefix.keys {
            byPrefix[key]?.sort { $0.number < $1.number }
        }

        var adj: [[Edge]] = Array(repeating: [], count: stations.count)
        var addedEdges: Set<String> = []

        func connect(_ a: Int, _ b: Int) {
            guard a != b else { return }
            let lo = min(a, b)
            let hi = max(a, b)
            let edgeKey = "\(lo)-\(hi)"
            guard !addedEdges.contains(edgeKey) else { return }
            addedEdges.insert(edgeKey)

            let stationA = stations[a]
            let stationB = stations[b]
            var matchedKm: Double?
            outer: for codeA in stationA.codes {
                for codeB in stationB.codes {
                    if let km = linkMap[Self.pairKey(codeA, codeB)] {
                        matchedKm = km
                        break outer
                    }
                }
            }

            let km: Double
            let isEstimated: Bool
            if let matchedKm {
                km = matchedKm
                isEstimated = false
            } else {
                let straightKm = stationA.location.distance(from: stationB.location) / 1000.0
                km = max(0.3, straightKm * 1.15)
                isEstimated = true
            }

            adj[a].append(Edge(toIndex: b, km: km, isEstimated: isEstimated))
            adj[b].append(Edge(toIndex: a, km: km, isEstimated: isEstimated))
        }

        func connectSequence(_ indices: [Int]) {
            guard indices.count >= 2 else { return }
            for i in 0..<(indices.count - 1) {
                connect(indices[i], indices[i + 1])
            }
        }

        let specialLoopPrefixes: Set<String> = ["BP", "SE", "SW", "PE", "PW", "STC", "PTC"]

        for (prefix, items) in byPrefix where !specialLoopPrefixes.contains(prefix) {
            connectSequence(items.map(\.index))
        }

        // Circle Line Stage 6 loop closure (last CC station back to CC4 Promenade)
        if let ccItems = byPrefix["CC"],
           let lastCC = ccItems.last?.index,
           let cc4 = ccItems.first(where: { $0.number == 4 })?.index {
            connect(lastCC, cc4)
        }

        // Changi Airport branch (if Tanah Merah lacks a bare CG code)
        if let cgItems = byPrefix["CG"],
           !cgItems.contains(where: { $0.number == 0 }),
           let cg1 = cgItems.first(where: { $0.number == 1 })?.index,
           let ew4 = byPrefix["EW"]?.first(where: { $0.number == 4 })?.index {
            connect(ew4, cg1)
        }

        // Bukit Panjang LRT: linear BP1..BP6 plus loop BP6..BP13..BP6
        if let bpItems = byPrefix["BP"] {
            connectSequence(bpItems.map(\.index))
            if let bp6 = bpItems.first(where: { $0.number == 6 })?.index,
               let bpLast = bpItems.last?.index {
                connect(bpLast, bp6)
            }
        }

        // Sengkang and Punggol LRT loops
        if let stc = byPrefix["STC"]?.first?.index {
            for loopPrefix in ["SE", "SW"] {
                if let items = byPrefix[loopPrefix], !items.isEmpty {
                    let indices = items.map(\.index)
                    connect(stc, indices[0])
                    connectSequence(indices)
                    connect(indices[indices.count - 1], stc)
                }
            }
        }
        if let ptc = byPrefix["PTC"]?.first?.index {
            for loopPrefix in ["PE", "PW"] {
                if let items = byPrefix[loopPrefix], !items.isEmpty {
                    let indices = items.map(\.index)
                    connect(ptc, indices[0])
                    connectSequence(indices)
                    connect(indices[indices.count - 1], ptc)
                }
            }
        }

        self.adjacency = adj
    }

    func calculate(from origin: MRTStation,
                   to destination: MRTStation,
                   fareTable: MRTFareTable) -> MRTFareResult? {
        guard let startIdx = indexByID[origin.id],
              let endIdx = indexByID[destination.id] else {
            return nil
        }

        let n = stations.count
        var dist = Array(repeating: Double.infinity, count: n)
        var prev = Array(repeating: -1, count: n)
        var usedEst = Array(repeating: false, count: n)
        var visited = Array(repeating: false, count: n)

        dist[startIdx] = 0.0

        for _ in 0..<n {
            var u = -1
            var best = Double.infinity
            for i in 0..<n where !visited[i] && dist[i] < best {
                best = dist[i]
                u = i
            }
            if u == -1 || u == endIdx { break }
            visited[u] = true

            for edge in adjacency[u] {
                let candidate = dist[u] + edge.km
                if candidate < dist[edge.toIndex] {
                    dist[edge.toIndex] = candidate
                    prev[edge.toIndex] = u
                    usedEst[edge.toIndex] = usedEst[u] || edge.isEstimated
                }
            }
        }

        guard dist[endIdx].isFinite else { return nil }

        var pathIndices: [Int] = []
        var cur = endIdx
        while cur != -1 {
            pathIndices.append(cur)
            if cur == startIdx { break }
            cur = prev[cur]
        }
        pathIndices.reverse()
        let path = pathIndices.map { stations[$0] }

        let totalKm = dist[endIdx]
        let roundedTenths = Int(floor(totalKm * 10.0 + 0.5))

        var exceptionAdjustment = 0
        outer: for codeA in origin.codes {
            for codeB in destination.codes {
                if let adj = exceptionMap[Self.pairKey(codeA, codeB)] {
                    exceptionAdjustment = adj
                    break outer
                }
            }
        }

        var faresByCardType: [MRTCardType: (regular: Int, earlyBird: Int)] = [:]
        for cardType in MRTCardType.allCases {
            if let regBase = fareTable.fareCents(forDistanceTenthsKm: roundedTenths,
                                                 cardType: cardType,
                                                 timeBand: .allOtherTimings),
               let ebBase = fareTable.fareCents(forDistanceTenthsKm: roundedTenths,
                                                cardType: cardType,
                                                timeBand: .before745am) {
                let delta = cardType.supportsExceptionDiscount ? exceptionAdjustment : 0
                faresByCardType[cardType] = (
                    regular: max(0, regBase + delta),
                    earlyBird: max(0, ebBase + delta)
                )
            }
        }

        return MRTFareResult(
            origin: origin,
            destination: destination,
            path: path,
            legs: buildLegs(for: path),
            exactDistanceKm: totalKm,
            roundedDistanceTenthsKm: roundedTenths,
            faresByCardType: faresByCardType,
            isExceptionPair: exceptionAdjustment != 0,
            usesEstimatedLink: usedEst[endIdx]
        )
    }

    private func buildLegs(for path: [MRTStation]) -> [MRTRouteLeg] {
        guard path.count >= 2 else { return [] }

        func sharedPrefixes(_ a: MRTStation, _ b: MRTStation) -> Set<String> {
            let pA = Set(a.codes.map { normalizePrefix(MRTLineStyle.prefix(of: $0)) })
            let pB = Set(b.codes.map { normalizePrefix(MRTLineStyle.prefix(of: $0)) })
            return pA.intersection(pB)
        }

        func normalizePrefix(_ prefix: String) -> String {
            switch prefix {
            case "CG": return "EW"
            case "CE": return "CC"
            case "SE", "SW", "STC": return "SK"
            case "PE", "PW", "PTC": return "PG"
            default: return prefix
            }
        }

        var legs: [MRTRouteLeg] = []
        var currentPrefix = sharedPrefixes(path[0], path[1]).first
            ?? normalizePrefix(MRTLineStyle.prefix(of: path[0].codes.first ?? ""))
        var currentStations: [MRTStation] = [path[0], path[1]]

        for i in 1..<(path.count - 1) {
            let stepPrefixes = sharedPrefixes(path[i], path[i + 1])
            if stepPrefixes.contains(currentPrefix) {
                currentStations.append(path[i + 1])
            } else {
                legs.append(MRTRouteLeg(
                    id: "\(legs.count)-\(currentPrefix)",
                    linePrefix: currentPrefix,
                    lineName: displayName(forNormalizedPrefix: currentPrefix),
                    stations: currentStations
                ))
                currentPrefix = stepPrefixes.first
                    ?? normalizePrefix(MRTLineStyle.prefix(of: path[i + 1].codes.first ?? ""))
                currentStations = [path[i], path[i + 1]]
            }
        }

        legs.append(MRTRouteLeg(
            id: "\(legs.count)-\(currentPrefix)",
            linePrefix: currentPrefix,
            lineName: displayName(forNormalizedPrefix: currentPrefix),
            stations: currentStations
        ))

        return legs
    }

    private func displayName(forNormalizedPrefix prefix: String) -> String {
        switch prefix {
        case "SK": return "Sengkang LRT"
        case "PG": return "Punggol LRT"
        default: return MRTLineStyle.lineName(forPrefix: prefix)
        }
    }

    private static func pairKey(_ a: String, _ b: String) -> String {
        let ca = a.uppercased()
        let cb = b.uppercased()
        return ca < cb ? "\(ca)|\(cb)" : "\(cb)|\(ca)"
    }
}
