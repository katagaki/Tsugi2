//
//  BusRoutePoint.swift
//  Buses
//
//  Created by 堅書 on 15/4/23.
//

import Foundation

class BusRoutePoint: Codable {

    var serviceNo: String
    var direction: BusRouteDirection
    var stopSequence: Int
    var stopCode: String

    enum CodingKeys: String, CodingKey {
        case serviceNo = "ServiceNo"
        case direction = "Direction"
        case stopSequence = "StopSequence"
        case stopCode = "BusStopCode"
    }

}
