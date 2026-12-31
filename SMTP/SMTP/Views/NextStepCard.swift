import SwiftUI

/// The one thing to do now, readable at a glance.
struct NextStepCard: View {
    @Binding var commute: Commute
    let timeline: Timeline
    let now: Date

    /// The ride you're on. -1 or less before the first one.
    private var current: Int { commute.stamps.count - 2 }
    /// The ride to catch next. Past the last one when there is none.
    private var next: Int { max(0, current + 1) }
    private var rides: [Ride] { commute.trip.rides }
    private var getOff: Date? {
        guard current >= 0, let exit = timeline.rides[current].exit, exit > now else { return nil }
        return exit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let getOff {
                headline("Get off in", until: getOff, isEstimate: false)
                stationLine(rides[current].exit)
            } else if next < rides.count {
                headline("Catch in", until: timeline.rides[next].train?.time,
                         isEstimate: timeline.rides[next].train?.isEstimate ?? false)
                stationLine(rides[next].boarding)
            } else {
                headline("Arrive in", until: timeline.arrival, isEstimate: false)
            }

            if next < rides.count {
                paces
            }

            Button(action: advance) {
                buttonLabel
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .padding(20)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 28))
    }

    private func headline(_ label: LocalizedStringKey, until date: Date?, isEstimate: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            if let date {
                Text(verbatim: (isEstimate ? "~" : "") + minutesAndSeconds(Int(date.timeIntervalSince(now))))
                    .font(.system(size: 76, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            } else {
                Text("No live train yet")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .padding(.vertical, 12)
            }
        }
    }

    @ViewBuilder
    private func stationLine(_ id: String?) -> some View {
        if let station = Subway.shared.station(id) {
            HStack(spacing: 8) {
                Circle().fill(station.line.color).frame(width: 14, height: 14)
                Text(station.line.name)
                Text(verbatim: station.shortName).fontWeight(.semibold)
            }
        }
    }

    /// The train you catch at each pace. A faster pace is listed only if it catches an earlier one.
    private var paces: some View {
        VStack(spacing: 8) {
            if let train = timeline.rides[next].train {
                paceRow(.normal, train: train)
            }
            ForEach(timeline.rides[next].faster, id: \.pace) { option in
                paceRow(option.pace, train: option.train)
            }
        }
    }

    private func paceRow(_ pace: Pace, train: Train) -> some View {
        HStack {
            Image(systemName: pace.symbol).frame(width: 28)
            Text(pace.name)
            Spacer()
            Text(verbatim: train.clock).monospacedDigit()
        }
        .fontWeight(.medium)
        .foregroundStyle(pace == .normal ? Color.primary : Color.orange)
    }

    @ViewBuilder
    private var buttonLabel: some View {
        if commute.stamps.isEmpty {
            Text("I'm leaving")
        } else if next < rides.count {
            Text("I'm on the train")
        } else {
            Text("I've arrived")
        }
    }

    private func advance() {
        if commute.stamps.count > rides.count {
            commute.stamps = []
        } else {
            commute.stamps.append(.now)
        }
    }
}
