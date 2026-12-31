import SwiftUI

/// The trip drawn as a metro line. Every part opens its own settings.
struct JourneyLine: View {
    let commute: Commute
    let timeline: Timeline
    let edit: (Editing) -> Void

    private var trip: Trip { commute.trip }

    var body: some View {
        VStack(spacing: 0) {
            RailRow(above: nil, below: .walk, node: .secondary) {
                Text("Start").foregroundStyle(.secondary)
                Spacer()
                if let leaveBy {
                    Text("Leave by \(leaveBy.clock), plus waiting")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            walkRow("Walk", trip.walkToStation, opens: .walkToStation)

            ForEach(Array(trip.rides.enumerated()), id: \.element.id) { index, ride in
                rideRows(ride, times: timeline.rides[index])
                    // Rides that are over.
                    .opacity(index < commute.stamps.count - 2 ? 0.35 : 1)
                if index < trip.rides.count - 1 {
                    walkRow("Transfer", ride.transfer, opens: .transfer(ride.id))
                }
            }

            walkRow("Walk", trip.walkFromStation, opens: .walkFromStation)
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
                    time(timeline.arrival?.clock)
                }
            }
        }
    }

    /// The deadline today.
    private var deadline: Date? {
        trip.arriveBy.flatMap {
            Calendar.current.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: .now)
        }
    }

    private var leaveBy: Date? {
        commute.stamps.isEmpty ? deadline.map { $0 - TimeInterval(trip.secondsWithoutWaits) } : nil
    }

    private func rideRows(_ ride: Ride, times: RideTimes) -> some View {
        let boarding = Subway.shared.station(ride.boarding)
        let exit = Subway.shared.station(ride.exit)
        let color = boarding?.line.color ?? .gray
        return part(opens: .ride(ride.id)) {
            VStack(spacing: 0) {
                RailRow(above: .walk, below: .ride(color), node: color) {
                    stationName(boarding)
                    Spacer()
                    time(times.train?.clock)
                }
                RailRow(above: .ride(color), below: .ride(color), node: nil) {
                    if let boarding {
                        Text(boarding.line.name)
                    }
                    Text("\(ride.minutes) min")
                    Spacer()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                RailRow(above: .ride(color), below: .walk, node: color) {
                    stationName(exit)
                    Spacer()
                    time(times.exit?.clock)
                }
            }
        }
    }

    private func walkRow(_ label: LocalizedStringKey, _ times: PaceTimes, opens editing: Editing) -> some View {
        part(opens: editing) {
            RailRow(above: .walk, below: .walk, node: nil) {
                Text(label)
                Text(verbatim: minutesAndSeconds(times.normal)).monospacedDigit()
                Spacer()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    private func part(opens editing: Editing, @ViewBuilder content: () -> some View) -> some View {
        Button { edit(editing) } label: {
            content().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func stationName(_ station: Station?) -> some View {
        if let station {
            Text(verbatim: station.shortName).font(.title3.weight(.semibold))
        } else {
            Text("Choose station").font(.title3.weight(.semibold)).foregroundStyle(.tint)
        }
    }

    @ViewBuilder
    private func time(_ text: String?) -> some View {
        if let text {
            Text(verbatim: text).monospacedDigit()
        }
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
