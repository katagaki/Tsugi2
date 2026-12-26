//
//  BusService.swift
//  Buses
//
//  Created by 堅書 on 2022/04/09.
//

import Foundation

struct BusService: Codable, Hashable {

    // Shared variables
    var serviceNo: String

    // BusArrivalv2 API
    var nextBus: BusArrivalInfo?
    var nextBus2: BusArrivalInfo?
    var nextBus3: BusArrivalInfo?

    // Favorites data model
    var busStopCode: String? = ""

    init(serviceNo: String) {
        self.serviceNo = serviceNo
    }

    enum CodingKeys: String, CodingKey {
        case serviceNo = "ServiceNo"
        case nextBus = "NextBus"
        case nextBus2 = "NextBus2"
        case nextBus3 = "NextBus3"
    }

}
