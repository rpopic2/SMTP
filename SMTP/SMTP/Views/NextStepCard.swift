import SwiftUI

/// The one thing to do now, readable at a glance.
struct NextStepCard: View {
    let hasLeft: Bool
    let route: Route
    let timeline: Timeline
    let now: Date
    let advance: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let ride = route.current?.ride, let getOff = timeline.getOff, getOff.time > now {
                headline("Get off in", until: getOff)
                rideLine(ride)
            } else if let leg = route.legs.first, let times = timeline.legs.first {
                headline("Catch in", until: times.train)
                rideLine(leg.ride)
            } else {
                headline("Arrive in", until: timeline.arrival)
            }

            if let times = timeline.legs.first {
                paces(times)
            }

            Button(action: advance) {
                Group {
                    if !hasLeft {
                        Text("I'm leaving")
                    } else if route.legs.isEmpty {
                        Text("I've arrived")
                    } else {
                        Text("I'm on the train")
                    }
                }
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

    private func headline(_ label: LocalizedStringKey, until moment: Moment?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            if let moment {
                Text(verbatim: (moment.isEstimate ? "~" : "") + minutesAndSeconds(Int(moment.time.timeIntervalSince(now))))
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

    private func rideLine(_ ride: Run) -> some View {
        let start = Subway.shared.station(ride.stations[0])
        let end = Subway.shared.station(ride.stations.last!)
        return HStack(spacing: 8) {
            Circle().fill(start.line.color).frame(width: 14, height: 14)
            Text(start.line.name)
            Text(verbatim: "\(start.shortName) → \(end.shortName)").fontWeight(.semibold)
        }
    }

    /// The train you catch at each pace. A faster pace is listed only if it catches an earlier one.
    private func paces(_ times: LegTimes) -> some View {
        VStack(spacing: 8) {
            if let train = times.train {
                paceRow(.normal, train: train)
            }
            ForEach(times.faster, id: \.pace) { option in
                paceRow(option.pace, train: option.train)
            }
        }
    }

    private func paceRow(_ pace: Pace, train: Moment) -> some View {
        HStack {
            Image(systemName: pace.symbol).frame(width: 28)
            Text(pace.name)
            Spacer()
            Text(verbatim: train.clock).monospacedDigit()
        }
        .fontWeight(.medium)
        .foregroundStyle(pace == .normal ? Color.primary : Color.orange)
    }
}
