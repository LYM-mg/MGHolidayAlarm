import SwiftUI

struct VIPBadge: View {
    var body: some View {
        Image(systemName: "crown.fill")
            .font(.caption.bold())
            .foregroundStyle(Color(red: 0.32, green: 0.19, blue: 0.03))
            .frame(width: 30, height: 30, alignment: .center)
            .background(Color(red: 1, green: 0.84, blue: 0.45), in: Circle())
            .accessibilityLabel(Text(verbatim: "VIP"))
            .accessibilityIdentifier("vipBadge")
    }
}
