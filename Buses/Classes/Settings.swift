//
//  Settings.swift
//  Buses
//
//  Created by 堅書 on 9/4/23.
//

import Foundation

enum Settings {

    static func registerDefaults() {}

    /// Clears data that may not match the installed version of the app.
    static func performLaunchMaintenance() {
        let defaults = UserDefaults.standard
        let currentVersion = "\(versionNumber).\(buildNumber)"
        if let previousVersion = defaults.string(forKey: "CurrentVersion"), previousVersion != currentVersion {
            log("App was either updated or downgraded! " +
                "Previously detected version was \(previousVersion), current version is \(currentVersion).")
            TransitCache.clear()
        }
        defaults.set(currentVersion, forKey: "CurrentVersion")

        // Bus stops used to be stored in UserDefaults before moving to TransitCache
        defaults.removeObject(forKey: "StoredBusStopList")
        defaults.removeObject(forKey: "StoredBusStopListUpdatedDate")
        // Full bus stop names, routes, and carousel size used to be optional
        defaults.removeObject(forKey: "UseProperText")
        defaults.removeObject(forKey: "ShowRoute")
        defaults.removeObject(forKey: "CarouselDisplayMode")
    }

}
