//
//  MoreMenu.swift
//  Buses
//
//  Created by 堅書 on 2022/06/11.
//

import SwiftUI

struct MoreMenu: View {

    @Environment(NavigationManager.self) var navigationManager
    @Environment(DataManager.self) var dataManager
    @Environment(Toaster.self) var toaster

    var body: some View {
        Menu {
            Section {
                Toggle("MRT.Map.ShowOnMap", isOn: Bindable(dataManager).showsMRTOnMap)
                Button {
                    Task {
                        do {
                            try await dataManager.reloadMRTData(forceServer: true)
                            toaster.showToast(
                                localized("MRT.Refresh.Success"),
                                type: .checkmark,
                                hidesAutomatically: true
                            )
                        } catch {
                            toaster.showToast(
                                localized("MRT.Refresh.Failed"),
                                type: .exclamation,
                                hidesAutomatically: true
                            )
                        }
                    }
                } label: {
                    Label("MRT.RefreshData", systemImage: "arrow.clockwise")
                }
            }
            Section {
                Link(destination: URL(string: "https://github.com/katagaki/Tsugi2")!) {
                    Label("More.GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                Button {
                    navigationManager.push(ViewPath.moreLicenses)
                } label: {
                    Label("More.Attributions", systemImage: "doc.text")
                }
            }
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 18.0, weight: .medium))
                .foregroundStyle(Color.primary)
                .frame(width: 48.0, height: 48.0)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .menuOrder(.fixed)
    }

}
