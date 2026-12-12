import SwiftUI

struct MRTRouteTimelineView: View {

    let legs: [MRTRouteLeg]

    @State private var expandedLegIDs: Set<String> = []

    private let trackColumnWidth: CGFloat = 24.0
    private let trackWidth: CGFloat = 3.0
    private let dotSize: CGFloat = 4.5
    private let dotSpacing: CGFloat = 5.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0.0) {
            ForEach(Array(legs.enumerated()), id: \.element.id) { legIndex, leg in
                let lineColor = MRTLineStyle.color(forLineName: leg.lineName)
                let prevLeg = legIndex > 0 ? legs[legIndex - 1] : nil
                let prevColor: Color? = prevLeg.map { MRTLineStyle.color(forLineName: $0.lineName) }
                let prevCollapsed: Bool = {
                    guard let prevLeg else { return false }
                    return prevLeg.stations.count > 2 && !expandedLegIDs.contains(prevLeg.id)
                }()
                let isLastLeg = legIndex == legs.count - 1
                let intermediateStations = leg.stations.count > 2
                    ? Array(leg.stations.dropFirst().dropLast())
                    : []
                let isExpanded = expandedLegIDs.contains(leg.id)
                let isCollapsed = !intermediateStations.isEmpty && !isExpanded

                if let first = leg.stations.first {
                    stationRow(
                        station: first,
                        subtitle: leg.lineName,
                        subtitleColor: lineColor,
                        upperColor: prevCollapsed ? nil : prevColor,
                        lowerColor: isCollapsed ? nil : lineColor,
                        markerColor: lineColor,
                        isMajor: true
                    )
                }

                if !intermediateStations.isEmpty {
                    foldRow(
                        leg: leg,
                        color: lineColor,
                        isExpanded: isExpanded
                    )

                    if isExpanded {
                        ForEach(intermediateStations) { station in
                            Button {
                                withAnimation(.snappy) {
                                    _ = expandedLegIDs.remove(leg.id)
                                }
                            } label: {
                                stationRow(
                                    station: station,
                                    subtitle: nil,
                                    subtitleColor: nil,
                                    upperColor: lineColor,
                                    lowerColor: lineColor,
                                    markerColor: lineColor,
                                    isMajor: false
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if isLastLeg, let last = leg.stations.last {
                    stationRow(
                        station: last,
                        subtitle: nil,
                        subtitleColor: nil,
                        upperColor: isCollapsed ? nil : lineColor,
                        lowerColor: nil,
                        markerColor: lineColor,
                        isMajor: true
                    )
                }
            }
        }
        .padding(.vertical, 4.0)
    }

    @ViewBuilder
    private func stationRow(station: MRTStation,
                            subtitle: String?,
                            subtitleColor: Color?,
                            upperColor: Color?,
                            lowerColor: Color?,
                            markerColor: Color,
                            isMajor: Bool) -> some View {
        let markerSize: CGFloat = isMajor ? 11.0 : 7.0
        HStack(alignment: .center, spacing: 10.0) {
            Circle()
                .fill(isMajor ? .white : Color(.systemBackground))
                .stroke(markerColor, lineWidth: isMajor ? 2.5 : 2.0)
                .frame(width: markerSize, height: markerSize)
                .frame(width: trackColumnWidth)

            VStack(alignment: .leading, spacing: 2.0) {
                Text(station.name)
                    .font(Font.custom("LTA-Identity", size: isMajor ? 17.0 : 15.0))
                    .foregroundStyle(isMajor ? .primary : .secondary)
                if let subtitle, let subtitleColor {
                    Text(subtitle)
                        .font(Font.custom("LTA-Identity", size: 12.0))
                        .foregroundStyle(subtitleColor)
                }
            }
            .padding(.vertical, isMajor ? 8.0 : 6.0)

            Spacer(minLength: 8.0)

            MRTStationCodeBadges(codes: station.codes, compact: true)
        }
        .background(alignment: .leading) {
            VStack(spacing: 0.0) {
                (upperColor ?? .clear)
                    .frame(width: trackWidth)
                (lowerColor ?? .clear)
                    .frame(width: trackWidth)
            }
            .frame(width: trackColumnWidth)
            // Slight vertical overlap prevents 1px seams between consecutive rows
            .padding(.vertical, -0.5)
        }
    }

    @ViewBuilder
    private func foldRow(leg: MRTRouteLeg, color: Color, isExpanded: Bool) -> some View {
        Button {
            withAnimation(.snappy) {
                if isExpanded {
                    _ = expandedLegIDs.remove(leg.id)
                } else {
                    _ = expandedLegIDs.insert(leg.id)
                }
            }
        } label: {
            HStack(alignment: .center, spacing: 10.0) {
                ZStack {
                    if !isExpanded {
                        VStack(spacing: dotSpacing) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle()
                                    .fill(color.opacity(0.65))
                                    .frame(width: dotSize, height: dotSize)
                            }
                        }
                    }
                }
                .frame(width: trackColumnWidth, height: 34.0)

                HStack(spacing: 5.0) {
                    Text(localized("MRT.Fare.StopsCount", replacing: "\(leg.stopCount)"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10.0, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }

                Spacer()
            }
            .background(alignment: .leading) {
                if isExpanded {
                    color
                        .frame(width: trackWidth)
                        .frame(width: trackColumnWidth)
                        .padding(.vertical, -0.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
