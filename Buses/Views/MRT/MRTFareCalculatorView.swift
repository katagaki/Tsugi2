import SwiftUI

struct MRTFareCalculatorView: View {

    @Environment(DataManager.self) var dataManager
    @Environment(Toaster.self) var toaster

    let initialOriginID: String?

    @State private var originStation: MRTStation?
    @State private var destinationStation: MRTStation?
    @State private var cardType: MRTCardType = .adult
    @State private var timeBand: MRTTimeBand = .allOtherTimings

    @State private var isPickingOrigin: Bool = false
    @State private var isPickingDestination: Bool = false
    @State private var loadError: String?

    init(initialOriginID: String? = nil) {
        self.initialOriginID = initialOriginID
    }

    private var fareResult: MRTFareResult? {
        guard let network = dataManager.mrtNetwork,
              let fareTable = dataManager.mrtFareTable,
              let origin = originStation,
              let destination = destinationStation,
              origin.id != destination.id else {
            return nil
        }
        let engine = MRTFareEngine(stations: network.stations, distanceData: dataManager.mrtDistanceData)
        return engine.calculate(from: origin, to: destination, fareTable: fareTable)
    }

    var body: some View {
        Group {
            if let network = dataManager.mrtNetwork, dataManager.mrtFareTable != nil {
                List {
                    routeSection
                    optionsSection
                    if let result = fareResult {
                        resultSection(result)
                        routeDetailsSection(result)
                    } else if let originStation, let destinationStation, originStation.id == destinationStation.id {
                        Section {
                            Text("MRT.Fare.SameStation")
                                .foregroundStyle(.secondary)
                        }
                    }
                    officialAndDataSection
                }
                .listStyle(.insetGrouped)
                .refreshable {
                    await loadData(forceServer: true)
                }
                .sheet(isPresented: $isPickingOrigin) {
                    MRTStationPickerView(
                        title: "MRT.Fare.SelectOrigin",
                        stations: network.stations,
                        selectedStationID: originStation?.id
                    ) { station in
                        originStation = station
                    }
                    .presentationDetents([.medium, .large])
                }
                .sheet(isPresented: $isPickingDestination) {
                    MRTStationPickerView(
                        title: "MRT.Fare.SelectDestination",
                        stations: network.stations,
                        selectedStationID: destinationStation?.id
                    ) { station in
                        destinationStation = station
                    }
                    .presentationDetents([.medium, .large])
                }
            } else if dataManager.isMRTDataLoading {
                ProgressView("MRT.Loading")
                    .progressViewStyle(.circular)
            } else if let loadError {
                ContentUnavailableView {
                    Label("MRT.LoadError.Title", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("MRT.Refresh") {
                        Task { await loadData(forceServer: true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("ViewTitle.FareCalculator")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadData(forceServer: false)
            applyInitialOriginIfNeeded()
        }
    }

    // MARK: - Sections

    private var routeSection: some View {
        Section {
            Button {
                isPickingOrigin = true
            } label: {
                stationPickerRow(
                    label: "MRT.Fare.From",
                    station: originStation
                )
            }
            .buttonStyle(.plain)

            Button {
                isPickingDestination = true
            } label: {
                stationPickerRow(
                    label: "MRT.Fare.To",
                    station: destinationStation
                )
            }
            .buttonStyle(.plain)

            if originStation != nil || destinationStation != nil {
                Button {
                    withAnimation(.snappy) {
                        swap(&originStation, &destinationStation)
                    }
                } label: {
                    Text("MRT.Fare.SwapStations")
                        .foregroundStyle(.primary)
                }
                .tint(.primary)
            }
        } header: {
            Text("MRT.Fare.Route")
        }
    }

    private var optionsSection: some View {
        Section {
            Picker("MRT.Fare.CardType", selection: $cardType) {
                ForEach(MRTCardType.allCases) { type in
                    Text(type.localizedTitleKey).tag(type)
                }
            }
            Picker("MRT.Fare.TimeBand", selection: $timeBand) {
                ForEach(MRTTimeBand.allCases) { band in
                    Text(band.localizedTitleKey).tag(band)
                }
            }
        }
    }

    private func resultSection(_ result: MRTFareResult) -> some View {
        Section {
            if let cents = result.fareCents(for: cardType, timeBand: timeBand) {
                Text(MRTFareResult.formatCents(cents))
                    .font(.system(size: 36.0, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .padding(.vertical, 4.0)
            }
        } header: {
            Text("MRT.Fare.EstimatedFare")
        }
    }

    private func routeDetailsSection(_ result: MRTFareResult) -> some View {
        Section {
            MRTRouteTimelineView(legs: result.legs)
        } header: {
            HStack {
                Text("MRT.Fare.ShortestPath")
                Spacer()
                let transfers = max(0, result.legs.count - 1)
                if transfers > 0 {
                    Text(localized("MRT.Fare.TransfersCount", replacing: "\(transfers)"))
                        .textCase(nil)
                }
            }
        }
    }

    private var officialAndDataSection: some View {
        Section {
            Link(destination: MRTDataService.officialFareCalculatorURL) {
                Label("MRT.Fare.OfficialCalculator", systemImage: "safari")
                    .foregroundStyle(.primary)
            }
            .tint(.primary)

            Button {
                Task { await loadData(forceServer: true) }
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2.0) {
                        Text("MRT.RefreshData")
                            .foregroundStyle(.primary)
                        if let updatedAt = dataManager.mrtUpdatedAt {
                            Text(localized("MRT.LastUpdated",
                                           replacing: updatedAt.formatted(date: .long, time: .omitted)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(.primary)
                }
            }
            .tint(.primary)
            .disabled(dataManager.isMRTDataLoading)
        } footer: {
            Text("MRT.Fare.Disclaimer")
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func stationPickerRow(label: LocalizedStringKey, station: MRTStation?) -> some View {
        HStack(spacing: 10.0) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(minWidth: 44.0, alignment: .leading)
            if let station {
                Text(station.name)
                    .font(Font.custom("LTA-Identity", size: 17.0))
                    .foregroundStyle(.primary)
                Spacer()
                MRTStationCodeBadges(codes: station.codes, compact: true)
            } else {
                Text("MRT.Fare.ChooseStation")
                    .foregroundStyle(.tertiary)
                Spacer()
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private func applyInitialOriginIfNeeded() {
        guard originStation == nil,
              let initialOriginID,
              let station = dataManager.mrtNetwork?.stations.first(where: { $0.id == initialOriginID }) else {
            return
        }
        originStation = station
    }

    private func loadData(forceServer: Bool) async {
        loadError = nil
        do {
            try await dataManager.reloadMRTData(forceServer: forceServer)
            if forceServer {
                toaster.showToast(
                    localized("MRT.Refresh.Success"),
                    type: .checkmark,
                    hidesAutomatically: true
                )
            }
        } catch {
            loadError = error.localizedDescription
            if forceServer {
                toaster.showToast(
                    localized("MRT.Refresh.Failed"),
                    type: .exclamation,
                    hidesAutomatically: true
                )
            }
        }
    }
}
