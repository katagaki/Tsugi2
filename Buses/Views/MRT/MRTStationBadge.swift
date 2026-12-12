import SwiftUI

struct MRTStationCodeBadges: View {
    let codes: [String]
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 4.0) {
            ForEach(codes, id: \.self) { code in
                Text(code)
                    .font(Font.custom("LTA-Identity", size: compact ? 11.0 : 13.0))
                    .foregroundStyle(MRTLineStyle.textColor(forStationCode: code))
                    .padding(.horizontal, compact ? 5.0 : 7.0)
                    .padding(.vertical, compact ? 2.0 : 3.0)
                    .background(
                        MRTLineStyle.color(forStationCode: code),
                        in: RoundedRectangle(cornerRadius: compact ? 4.0 : 5.0, style: .continuous)
                    )
            }
        }
    }
}
