//
//  BusNumberPlateView.swift
//  Buses
//
//  Created by 堅書 on 2022/06/14.
//

import SwiftUI

struct BusNumberPlateView: View {

    @Binding var carouselDisplayMode: CarouselDisplayMode

    @State var serviceNo: String

    /// Keeps the plate apart from what shows through a translucent background.
    var hasOutline: Bool = false

    var body: some View {
        HStack(alignment: .center) {
            Text(serviceNo)
                .font(Font.custom("LTA-Identity", fixedSize: carouselDisplayMode.fontSize()))
                .foregroundColor(.white)
                .padding(.horizontal, 8.0)
                .padding(.bottom, 1.0)
                .frame(minWidth: 0, maxWidth: .infinity)
                .lineLimit(1)
        }
        .background {
            Color("PlateColor")
                .clipShape(RoundedRectangle(cornerRadius: carouselDisplayMode.cornerRadius()))
                .overlay {
                    if hasOutline {
                        RoundedRectangle(cornerRadius: carouselDisplayMode.cornerRadius())
                            .strokeBorder(.white.opacity(0.18), lineWidth: 1.0)
                    }
                }
        }
        .frame(minWidth: carouselDisplayMode.width(),
               maxWidth: carouselDisplayMode.width(),
               minHeight: 0,
               maxHeight: .infinity,
               alignment: .center)
    }

}
