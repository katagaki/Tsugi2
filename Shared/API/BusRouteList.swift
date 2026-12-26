//
//  BusRouteList.swift
//  Buses
//
//  Created by 堅書 on 15/4/23.
//

import Foundation

class BusRouteList: Codable {

    var busRoutePoints: [BusRoutePoint] = []

    enum CodingKeys: String, CodingKey {
        case busRoutePoints = "value"
    }

}
