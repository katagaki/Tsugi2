//
//  BusNumberPlateView.swift
//  Buses
//
//  Created by 堅書 on 2022/06/14.
//

import SwiftUI

struct BusNumberPlateView: View {

    var serviceNo: String
    var width: CGFloat = 80.0
    var fontSize: CGFloat = 24.0
    var cornerRadius: CGFloat = 10.0

    /// Keeps the plate apart from what shows through a translucent background.
    var hasOutline: Bool = false

    var body: some View {
        HStack(alignment: .center) {
            Text(serviceNo)
                .font(Font.custom("LTA-Identity", fixedSize: fontSize))
                .foregroundColor(.white)
                .padding(.horizontal, 6.0)
                .padding(.bottom, 1.0)
                .frame(minWidth: 0, maxWidth: .infinity)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .background {
            Color("PlateColor")
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    if hasOutline {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 1.0)
                    }
                }
        }
        .frame(minWidth: width,
               maxWidth: width,
               minHeight: 0,
               maxHeight: .infinity,
               alignment: .center)
    }

}
