import CoreLocation
import SwiftUI

struct MRTCoordinate: Codable, Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct MRTStation: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let nameZhHans: String?
    let nameTa: String?
    let codes: [String]
    let latitude: Double
    let longitude: Double
    let isLRT: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    var codesDisplay: String {
        codes.joined(separator: " / ")
    }

    var primaryColor: Color {
        codes.first.map { MRTLineStyle.color(forStationCode: $0) } ?? MRTLineStyle.lrtColor
    }

    func matches(_ query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        if name.localizedCaseInsensitiveContains(trimmed) { return true }
        if codes.contains(where: { $0.localizedCaseInsensitiveContains(trimmed) }) { return true }
        if let nameZhHans, nameZhHans.localizedCaseInsensitiveContains(trimmed) { return true }
        if let nameTa, nameTa.localizedCaseInsensitiveContains(trimmed) { return true }
        return false
    }
}

struct MRTLine: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let lineColorName: String
    let isLRT: Bool
    let segments: [[MRTCoordinate]]

    var color: Color {
        MRTLineStyle.color(forLineName: name)
    }
}

struct MRTNetwork: Codable, Sendable {
    let stations: [MRTStation]
    let lines: [MRTLine]
}

enum MRTLineStyle {

    static let nsColor = Color(red: 0.831, green: 0.180, blue: 0.071)
    static let ewColor = Color(red: 0.000, green: 0.588, blue: 0.271)
    static let neColor = Color(red: 0.600, green: 0.000, blue: 0.667)
    static let ccColor = Color(red: 0.980, green: 0.620, blue: 0.051)
    static let dtColor = Color(red: 0.000, green: 0.369, blue: 0.769)
    static let teColor = Color(red: 0.616, green: 0.357, blue: 0.145)
    static let jrColor = Color(red: 0.000, green: 0.600, blue: 0.667)
    static let crColor = Color(red: 0.592, green: 0.776, blue: 0.086)
    static let lrtColor = Color(red: 0.455, green: 0.518, blue: 0.467)

    static func prefix(of stationCode: String) -> String {
        String(stationCode.prefix(while: { $0.isLetter })).uppercased()
    }

    static func number(of stationCode: String) -> Int {
        Int(stationCode.drop(while: { $0.isLetter })) ?? 0
    }

    static func color(forStationCode code: String) -> Color {
        switch prefix(of: code) {
        case "NS": return nsColor
        case "EW", "CG": return ewColor
        case "NE": return neColor
        case "CC", "CE": return ccColor
        case "DT": return dtColor
        case "TE": return teColor
        case "JR", "JS", "JW", "JE": return jrColor
        case "CR", "CP": return crColor
        default: return lrtColor
        }
    }

    static func color(forLineName name: String) -> Color {
        let lower = name.lowercased()
        if lower.contains("north south") { return nsColor }
        if lower.contains("east west") { return ewColor }
        if lower.contains("north east") { return neColor }
        if lower.contains("circle") { return ccColor }
        if lower.contains("downtown") { return dtColor }
        if lower.contains("thomson") { return teColor }
        if lower.contains("jurong") { return jrColor }
        if lower.contains("cross island") { return crColor }
        return lrtColor
    }

    static func lineName(forPrefix prefix: String) -> String {
        switch prefix.uppercased() {
        case "NS": return "North South Line"
        case "EW", "CG": return "East West Line"
        case "NE": return "North East Line"
        case "CC", "CE": return "Circle Line"
        case "DT": return "Downtown Line"
        case "TE": return "Thomson-East Coast Line"
        case "JR", "JS", "JW", "JE": return "Jurong Region Line"
        case "CR", "CP": return "Cross Island Line"
        case "BP": return "Bukit Panjang LRT"
        case "SE", "SW", "STC": return "Sengkang LRT"
        case "PE", "PW", "PTC": return "Punggol LRT"
        default: return prefix
        }
    }

    static func textColor(forStationCode code: String) -> Color {
        switch prefix(of: code) {
        case "CC", "CE": return .black
        default: return .white
        }
    }
}

enum MRTCardType: String, CaseIterable, Identifiable, Codable, Sendable {
    case adult
    case student
    case senior
    case workfare
    case disability

    var id: String { rawValue }

    var localizedTitleKey: LocalizedStringKey {
        switch self {
        case .adult: return "MRT.Fare.CardType.Adult"
        case .student: return "MRT.Fare.CardType.Student"
        case .senior: return "MRT.Fare.CardType.Senior"
        case .workfare: return "MRT.Fare.CardType.Workfare"
        case .disability: return "MRT.Fare.CardType.Disability"
        }
    }

    var supportsExceptionDiscount: Bool {
        self == .adult || self == .workfare
    }

    static func parse(_ raw: String) -> MRTCardType? {
        let lower = raw.lowercased()
        if lower.contains("adult") { return .adult }
        if lower.contains("student") { return .student }
        if lower.contains("senior") { return .senior }
        if lower.contains("workfare") { return .workfare }
        if lower.contains("disab") || lower.contains("diabil") { return .disability }
        return nil
    }
}

enum MRTTimeBand: String, CaseIterable, Identifiable, Codable, Sendable {
    case allOtherTimings
    case before745am

    var id: String { rawValue }

    var localizedTitleKey: LocalizedStringKey {
        switch self {
        case .allOtherTimings: return "MRT.Fare.TimeBand.Regular"
        case .before745am: return "MRT.Fare.TimeBand.EarlyBird"
        }
    }

    static func parse(_ raw: String) -> MRTTimeBand? {
        let lower = raw.lowercased()
        if lower.contains("7.45") || lower.contains("7:45") || lower.contains("before") {
            return .before745am
        }
        if lower.contains("other") || lower.contains("all") {
            return .allOtherTimings
        }
        return nil
    }
}

struct MRTFareBand: Codable, Hashable, Sendable {
    let maxDistanceTenthsKm: Int
    let fareCents: Int
}

struct MRTFareTable: Codable, Sendable {
    let bands: [String: [MRTFareBand]]

    static func key(cardType: MRTCardType, timeBand: MRTTimeBand) -> String {
        "\(cardType.rawValue)|\(timeBand.rawValue)"
    }

    func fareCents(forDistanceTenthsKm distanceTenthsKm: Int,
                   cardType: MRTCardType,
                   timeBand: MRTTimeBand) -> Int? {
        guard let list = bands[Self.key(cardType: cardType, timeBand: timeBand)] else {
            return nil
        }
        return list.first(where: { distanceTenthsKm <= $0.maxDistanceTenthsKm })?.fareCents
            ?? list.last?.fareCents
    }
}

struct MRTLinkDistance: Codable, Sendable {
    let from: String
    let to: String
    let km: Double
}

struct MRTFareException: Codable, Sendable {
    let from: String
    let to: String
    let adjustmentCents: Int
}

struct MRTDistanceData: Codable, Sendable {
    let links: [MRTLinkDistance]
    let exceptions: [MRTFareException]
}
