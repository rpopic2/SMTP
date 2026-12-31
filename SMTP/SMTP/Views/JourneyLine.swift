import SwiftUI

/// The route drawn as a metro line. The parts at both ends open their settings.
struct JourneyLine: View {
    let commute: Commute
    let route: Route
    let timeline: Timeline
    let now: Date
    let edit: (Editing) -> Void

    var body: some View {
        VStack(spacing: 0) {
            RailRow(above: nil, below: .walk, node: .secondary) {
                Text("Start").foregroundStyle(.secondary)
                Spacer()
                if let leaveBy {
                    Text("Leave by about \(leaveBy.clock)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            part(opens: .fromWalk) { walkRow("Walk", seconds: commute.from.walk) }

            // Rides that are over.
            ForEach(Array(commute.boarded.dropLast().enumerated()), id: \.offset) { _, boarding in
                rideRows(boarding.ride, boarding: nil, exit: nil).opacity(0.35)
                walkRow("Transfer", seconds: nil)
            }
            if let ride = route.current?.ride {
                rideRows(ride, boarding: nil, exit: timeline.getOff)
            }
            ForEach(Array(zip(route.legs, timeline.legs).enumerated()), id: \.offset) { index, leg in
                if index > 0 || route.current != nil {
                    walkRow("Transfer", seconds: leg.0.walk)
                }
                rideRows(leg.0.ride, boarding: leg.1.boarding, exit: leg.1.exit)
            }

            part(opens: .toWalk) { walkRow("Walk", seconds: commute.to.walk) }
            part(opens: .deadline) {
                RailRow(above: .walk, below: nil, node: .primary) {
                    VStack(alignment: .leading) {
                        Text("Destination").fontWeight(.semibold)
                        Group {
                            if let deadline {
                                Text("Arrive by \(deadline.clock)")
                            } else {
                                Text("Set arrival time")
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(verbatim: timeline.arrival.clock).monospacedDigit()
                }
            }
        }
    }

    /// The deadline today.
    private var deadline: Date? {
        commute.to.arriveBy.flatMap {
            Calendar.current.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: now)
        }
    }

    /// If the trip then takes as long as it does now.
    private var leaveBy: Date? {
        commute.left == nil ? deadline.map { $0 - timeline.arrival.time.timeIntervalSince(now) } : nil
    }

    private func rideRows(_ ride: Run, boarding: Moment?, exit: Moment?) -> some View {
        let start = Subway.shared.station(ride.stations[0])
        let color = start.line.color
        return VStack(spacing: 0) {
            stopRow(start, above: .walk, below: .ride(color), time: boarding)
            RailRow(above: .ride(color), below: .ride(color), node: nil) {
                Text(start.line.name)
                Text("\(ride.seconds.last! / 60) min")
                Spacer()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            stopRow(Subway.shared.station(ride.stations.last!), above: .ride(color), below: .walk, time: exit)
        }
    }

    private func stopRow(_ station: Station, above: Rail, below: Rail, time: Moment?) -> some View {
        RailRow(above: above, below: below, node: station.line.color) {
            Text(verbatim: station.shortName).font(.title3.weight(.semibold))
            Spacer()
            if let time {
                Text(verbatim: time.clock).monospacedDigit()
            }
        }
    }

    private func walkRow(_ label: LocalizedStringKey, seconds: Int?) -> some View {
        RailRow(above: .walk, below: .walk, node: nil) {
            Text(label)
            if let seconds {
                Text(verbatim: minutesAndSeconds(seconds)).monospacedDigit()
            }
            Spacer()
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private func part(opens editing: Editing, @ViewBuilder content: () -> some View) -> some View {
        Button { edit(editing) } label: {
            content().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private enum Rail {
    case walk
    case ride(Color)
}

/// One row of the line: a piece of rail, an optional stop on it, and the text beside it.
private struct RailRow<Content: View>: View {
    let above: Rail?
    let below: Rail?
    let node: Color?
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                VStack(spacing: 0) {
                    segment(above)
                    segment(below)
                }
                if let node {
                    Circle()
                        .fill(.background)
                        .stroke(node, lineWidth: 5)
                        .frame(width: 18, height: 18)
                }
            }
            .frame(width: 24)
            HStack { content }
                .padding(.vertical, 10)
        }
        // The rail is as tall as the text needs, so the rows join up.
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func segment(_ rail: Rail?) -> some View {
        switch rail {
        case nil:
            Color.clear
        case .walk:
            VerticalLine()
                .stroke(.tertiary, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.1, 8]))
        case .ride(let color):
            Rectangle().fill(color).frame(width: 10)
        }
    }
}

private struct VerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}
