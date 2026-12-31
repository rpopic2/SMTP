import SwiftUI

/// Where from, where to, and a button that turns the trip around.
struct TripHeader: View {
    @Binding var commute: Commute
    let edit: (Editing) -> Void

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                field(commute.from, placeholder: "Starting station", symbol: "circle", opens: .from)
                Divider()
                field(commute.to, placeholder: "Destination station", symbol: "mappin.circle.fill", opens: .to)
            }
            Button("Reverse", systemImage: "arrow.up.arrow.down") { commute.reverse() }
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
        }
        .padding(.horizontal, 20)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 28))
    }

    private func field(_ end: End, placeholder: LocalizedStringKey, symbol: String, opens editing: Editing) -> some View {
        Button { edit(editing) } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 24).foregroundStyle(.secondary)
                if let place = Subway.shared.place(end.place) {
                    Text(verbatim: place.name).fontWeight(.semibold)
                } else {
                    Text(placeholder).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .font(.title3)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
