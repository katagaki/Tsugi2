//
//  ToolIntents.swift
//  Buses
//
//  Created by 堅書 on 2026/12/12.
//

import AppIntents

// @AppIntent(.tool) cannot be applied to intents that deploy below iOS 27.3.
@available(iOS 27.3, *)
extension GetBusArrivalsIntent: ToolIntent {}

@available(iOS 27.3, *)
extension GetLocationArrivalsIntent: ToolIntent {}

@available(iOS 27.3, *)
extension GetNearbyBusStopsIntent: ToolIntent {}

@available(iOS 27.3, *)
extension OpenBusStopIntent: ToolIntent {}
