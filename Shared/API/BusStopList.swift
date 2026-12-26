//
//  BusStopList.swift
//  Buses
//
//  Created by 堅書 on 2022/04/11.
//

import Foundation

class BusStopList: Codable {

    // BusStops API
    var busStops: [BusStop] = []

    enum CodingKeys: String, CodingKey {
        case busStops = "value"
    }

}
