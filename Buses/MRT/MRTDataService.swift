import Foundation

enum MRTDataService {

    static let railGeoJSONURL = URL(
        string: "https://raw.githubusercontent.com/cheeaun/sgraildata/master/data/v1/sg-rail.geojson"
    )!

    static let fareDatasetID = "d_2ca29f673b89e0cfddbb7c74516fa4d3"

    static let officialFareCalculatorURL = URL(
        string: "https://www.lta.gov.sg/content/ltagov/en/map/fare-calculator.html"
    )!

    static let officialRailMapURL = URL(
        string: "https://www.lta.gov.sg/content/ltagov/en/map/train.html"
    )!

    static func loadBundledDistances() -> MRTDistanceData {
        guard let url = Bundle.main.url(forResource: "MRTDistances", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(MRTDistanceData.self, from: data) else {
            log("Could not load bundled MRTDistances.json.", level: .error)
            return MRTDistanceData(links: [], exceptions: [])
        }
        return decoded
    }

    static func fetchNetwork() async throws -> MRTNetwork {
        let (data, response) = try await URLSession.shared.data(from: railGeoJSONURL)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TransitAPIError.badResponse(statusCode: http.statusCode)
        }
        return try parseGeoJSON(data)
    }

    static func fetchFareTable() async throws -> MRTFareTable {
        var allRecords: [FareRecord] = []
        var offset = 0
        let pageSize = 500

        while true {
            let url = URL(
                string: "https://data.gov.sg/api/action/datastore_search?resource_id=\(fareDatasetID)&limit=\(pageSize)&offset=\(offset)"
            )!
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw TransitAPIError.badResponse(statusCode: http.statusCode)
            }
            let page = try JSONDecoder().decode(FareSearchResponse.self, from: data)
            guard page.success else { throw TransitAPIError.undecodable }
            allRecords.append(contentsOf: page.result.records)
            if allRecords.count >= page.result.total || page.result.records.isEmpty {
                break
            }
            offset += pageSize
        }

        return parseFareRecords(allRecords)
    }

    // MARK: - GeoJSON Parsing

    private static func parseGeoJSON(_ data: Data) throws -> MRTNetwork {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let features = root["features"] as? [[String: Any]] else {
            throw TransitAPIError.undecodable
        }

        var stations: [MRTStation] = []
        var lines: [MRTLine] = []

        for feature in features {
            guard let geometry = feature["geometry"] as? [String: Any],
                  let geomType = geometry["type"] as? String,
                  let properties = feature["properties"] as? [String: Any] else {
                continue
            }

            if geomType == "Point",
               (properties["stop_type"] as? String) == "station",
               let coords = geometry["coordinates"] as? [Double],
               coords.count >= 2,
               let name = properties["name"] as? String,
               let rawCodes = properties["station_codes"] as? String {
                let codes = rawCodes
                    .split(separator: "-")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                guard !codes.isEmpty else { continue }
                let network = (properties["network"] as? String) ?? ""
                let station = MRTStation(
                    id: rawCodes,
                    name: name,
                    nameZhHans: properties["name_zh-Hans"] as? String,
                    nameTa: properties["name_ta"] as? String,
                    codes: codes,
                    latitude: coords[1],
                    longitude: coords[0],
                    isLRT: network.lowercased().contains("lrt")
                )
                stations.append(station)
            } else if geomType == "LineString",
                      let rawCoords = geometry["coordinates"] as? [[Double]],
                      let name = properties["name"] as? String {
                let segment = rawCoords.compactMap { pair -> MRTCoordinate? in
                    guard pair.count >= 2 else { return nil }
                    return MRTCoordinate(latitude: pair[1], longitude: pair[0])
                }
                guard segment.count >= 2 else { continue }
                let network = (properties["network"] as? String) ?? ""
                lines.append(MRTLine(
                    id: name,
                    name: name,
                    lineColorName: (properties["line_color"] as? String) ?? "gray",
                    isLRT: network.lowercased().contains("lrt"),
                    segments: [segment]
                ))
            } else if geomType == "MultiLineString",
                      let rawSegments = geometry["coordinates"] as? [[[Double]]],
                      let name = properties["name"] as? String {
                let segments = rawSegments.compactMap { rawCoords -> [MRTCoordinate]? in
                    let segment = rawCoords.compactMap { pair -> MRTCoordinate? in
                        guard pair.count >= 2 else { return nil }
                        return MRTCoordinate(latitude: pair[1], longitude: pair[0])
                    }
                    return segment.count >= 2 ? segment : nil
                }
                guard !segments.isEmpty else { continue }
                let network = (properties["network"] as? String) ?? ""
                lines.append(MRTLine(
                    id: name,
                    name: name,
                    lineColorName: (properties["line_color"] as? String) ?? "gray",
                    isLRT: network.lowercased().contains("lrt"),
                    segments: segments
                ))
            }
        }

        stations.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        lines.sort {
            if $0.isLRT != $1.isLRT { return !$0.isLRT }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }

        guard !stations.isEmpty else { throw TransitAPIError.undecodable }
        return MRTNetwork(stations: stations, lines: lines)
    }

    // MARK: - Fare Table Parsing

    private struct FareSearchResponse: Decodable {
        let success: Bool
        let result: FareSearchResult
    }

    private struct FareSearchResult: Decodable {
        let records: [FareRecord]
        let total: Int
    }

    private struct FareRecord: Decodable {
        let fareType: String
        let applicableTime: String
        let distance: String
        let farePerRide: String

        enum CodingKeys: String, CodingKey {
            case fareType = "fare_type"
            case applicableTime = "applicable_time"
            case distance
            case farePerRide = "fare_per_ride"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            fareType = try container.decode(String.self, forKey: .fareType)
            applicableTime = try container.decode(String.self, forKey: .applicableTime)
            distance = try container.decode(String.self, forKey: .distance)
            if let str = try? container.decode(String.self, forKey: .farePerRide) {
                farePerRide = str
            } else if let num = try? container.decode(Int.self, forKey: .farePerRide) {
                farePerRide = String(num)
            } else if let dbl = try? container.decode(Double.self, forKey: .farePerRide) {
                farePerRide = String(Int(dbl.rounded()))
            } else {
                throw DecodingError.dataCorruptedError(
                    forKey: .farePerRide,
                    in: container,
                    debugDescription: "Expected fare_per_ride to be String or numeric."
                )
            }
        }
    }

    private static func parseFareRecords(_ records: [FareRecord]) -> MRTFareTable {
        var grouped: [String: [MRTFareBand]] = [:]

        for record in records {
            guard let cardType = MRTCardType.parse(record.fareType),
                  let timeBand = MRTTimeBand.parse(record.applicableTime),
                  let fareCents = Int(record.farePerRide.trimmingCharacters(in: .whitespaces)),
                  let maxTenths = parseMaxDistanceTenthsKm(record.distance) else {
                continue
            }
            let key = MRTFareTable.key(cardType: cardType, timeBand: timeBand)
            grouped[key, default: []].append(MRTFareBand(maxDistanceTenthsKm: maxTenths, fareCents: fareCents))
        }

        for key in grouped.keys {
            grouped[key]?.sort { $0.maxDistanceTenthsKm < $1.maxDistanceTenthsKm }
        }

        return MRTFareTable(bands: grouped)
    }

    private static func parseMaxDistanceTenthsKm(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("over") {
            return Int.max
        }
        let pattern = /[\d]+(?:\.[\d]+)?/
        let matches = trimmed.matches(of: pattern)
        guard let lastMatch = matches.last,
              let km = Double(lastMatch.output) else {
            return nil
        }
        return Int((km * 10.0).rounded())
    }
}
