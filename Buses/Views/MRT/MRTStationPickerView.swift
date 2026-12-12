import CoreLocation
import SwiftUI

struct MRTStationPickerView: View {

    @Environment(\.dismiss) var dismiss
    @Environment(LocationManager.self) var locationManager

    let title: LocalizedStringKey
    let stations: [MRTStation]
    let selectedStationID: String?
    let onSelect: (MRTStation) -> Void

    @State private var searchText: String = ""

    private var filteredStations: [MRTStation] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return stations }
        return stations.filter { $0.matches(trimmed) }
    }

    private var nearestStations: [(station: MRTStation, distance: CLLocationDistance)] {
        guard searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let userLocation = locationManager.shared.location else {
            return []
        }
        return stations
            .map { ($0, $0.location.distance(from: userLocation)) }
            .sorted { $0.1 < $1.1 }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        NavigationStack {
            List {
                if !nearestStations.isEmpty {
                    Section("MRT.Picker.Nearest") {
                        ForEach(nearestStations, id: \.station.id) { item in
                            stationRow(item.station, distance: item.distance)
                        }
                    }
                }
                Section {
                    ForEach(filteredStations) { station in
                        stationRow(station, distance: nil)
                    }
                } header: {
                    if !nearestStations.isEmpty {
                        Text("MRT.Picker.AllStations")
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $searchText, prompt: Text("MRT.Picker.SearchPrompt"))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func stationRow(_ station: MRTStation, distance: CLLocationDistance?) -> some View {
        Button {
            onSelect(station)
            dismiss()
        } label: {
            HStack(spacing: 8.0) {
                VStack(alignment: .leading, spacing: 2.0) {
                    Text(station.name)
                        .font(Font.custom("LTA-Identity", size: 17.0))
                        .foregroundStyle(.primary)
                    if let distance {
                        Text(formatDistance(distance))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                MRTStationCodeBadges(codes: station.codes, compact: true)
                if station.id == selectedStationID {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func formatDistance(_ meters: CLLocationDistance) -> String {
        if meters < 1000 {
            return "\(Int(meters.rounded())) m"
        }
        return String(format: "%.1f km", meters / 1000.0)
    }
}
