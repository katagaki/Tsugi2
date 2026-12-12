import CoreLocation
import SwiftUI

struct MRTStationView: View {

    @Environment(DataManager.self) var dataManager
    @Environment(NavigationManager.self) var navigationManager

    let station: MRTStation

    private var localizedSubtitle: String? {
        let parts = [station.nameZhHans, station.nameTa].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var nearbyBusStops: [BusStop] {
        let stationLocation = station.location
        return dataManager.busStops
            .compactMap { stop -> (BusStop, CLLocationDistance)? in
                guard let lat = stop.latitude, let lon = stop.longitude else { return nil }
                let dist = CLLocation(latitude: lat, longitude: lon).distance(from: stationLocation)
                return dist <= 300.0 ? (stop, dist) : nil
            }
            .sorted { $0.1 < $1.1 }
            .prefix(5)
            .map(\.0)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8.0) {
                    HStack(alignment: .center, spacing: 8.0) {
                        Text(station.name)
                            .font(Font.custom("LTA-Identity", size: 22.0))
                        Spacer()
                        MRTStationCodeBadges(codes: station.codes)
                    }
                    if let localizedSubtitle {
                        Text(localizedSubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4.0)

                NavigationLink(value: ViewPath.fareCalculatorFrom(station.id)) {
                    Text("MRT.Map.CalculateFareFromHere")
                        .foregroundStyle(.primary)
                }
            }

            if !nearbyBusStops.isEmpty {
                Section("TabTitle.Nearby") {
                    ForEach(nearbyBusStops, id: \.code) { stop in
                        NavigationLink(value: ViewPath.busStop(stop)) {
                            ListBusStopRow(busStop: .constant(stop))
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .contentMargins(.top, 0.0, for: .scrollContent)
        .navigationTitle(station.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(station.name)
                    .font(Font.custom("LTA-Identity", size: 16.0))
            }
        }
        .onAppear {
            dataManager.selectedMRTStation = station
        }
        .onDisappear {
            if dataManager.selectedMRTStation?.id == station.id {
                dataManager.selectedMRTStation = nil
            }
        }
    }
}
