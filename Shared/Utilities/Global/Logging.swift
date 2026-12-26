//
//  Logging.swift
//  Buses
//
//  Created by 堅書 on 2022/04/14.
//

import Foundation
import os

let versionNumber: String = Bundle.main.infoDictionary!["CFBundleShortVersionString"] as? String ?? "Dev"
let buildNumber: String = Bundle.main.infoDictionary!["CFBundleVersion"] as? String ?? "Dev"

public func log(_ text: String, level: OSLogType = .info) {
    os_log("%s", log: .default, type: level, text)
}
