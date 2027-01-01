import SwiftUI

/// The route drawn as a metro line. Before you leave, it edits the trip. After that, its rides
/// let you say where you are.
struct JourneyLine: View {
    let commute: Commute
    let route: Route
    let timeline: Timeline
    let now: Date
    let move: (Position) -> Void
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
            ForEach(Array(commute.boarded.dropLast().enumerated()), id: \.offset) { index, boarding in
                rideRows(boarding.ride, index: index, boarding: nil, exit: nil).opacity(0.35)
                walkRow("Transfer", seconds: nil)
            }
            if let ride = route.current?.ride {
                rideRows(ride, index: commute.boarded.count - 1, boarding: nil, exit: timeline.getOff)
            }
            ForEach(Array(zip(route.legs, timeline.legs).enumerated()), id: \.offset) { index, leg in
                if index > 0 || route.current != nil {
                    walkRow("Transfer", seconds: leg.0.walk)
                }
                rideRows(leg.0.ride, index: commute.boarded.count + index, boarding: leg.1.boarding, exit: leg.1.exit)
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

    private func rideRows(_ ride: Run, index: Int, boarding: Moment?, exit: Moment?) -> some View {
        let start = Subway.shared.station(ride.stations[0])
        let color = start.line.color
        return VStack(spacing: 0) {
            stopRow(start, above: .walk, below: .ride(color), time: boarding,
                    opens: commute.left == nil && index == 0 ? .from : nil)
            RailRow(above: .ride(color), below: .ride(color), node: nil) {
                Text(start.line.name)
                Text("\(ride.seconds.last! / 60) min")
                Spacer()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            stopRow(Subway.shared.station(ride.stations.last!), above: .ride(color), below: .walk, time: exit,
                    opens: commute.left == nil && index == route.legs.count - 1 ? .to : nil)
        }
        .overlay {
            if commute.left != nil {
                StationMenu(ride: ride, index: index, move: move).equatable()
            }
        }
    }

    @ViewBuilder
    private func stopRow(_ station: Station, above: Rail, below: Rail, time: Moment?, opens editing: Editing?) -> some View {
        let row = RailRow(above: above, below: below, node: station.line.color) {
            Text(verbatim: station.shortName).font(.title3.weight(.semibold))
            if editing != nil {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            Spacer()
            if let time {
                Text(verbatim: time.clock).monospacedDigit()
            }
        }
        if let editing {
            part(opens: editing) { row }
        } else {
            row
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

/// The line before both stations are chosen.
struct EmptyLine: View {
    let commute: Commute
    let edit: (Editing) -> Void

    var body: some View {
        VStack(spacing: 0) {
            row(commute.from, placeholder: "Starting station", above: nil, below: .walk, opens: .from)
            row(commute.to, placeholder: "Destination station", above: .walk, below: nil, opens: .to)
        }
    }

    private func row(_ end: End, placeholder: LocalizedStringKey, above: Rail?, below: Rail?,
                     opens editing: Editing) -> some View {
        Button { edit(editing) } label: {
            RailRow(above: above, below: below, node: .primary) {
                if let place = Subway.shared.place(end.place) {
                    Text(verbatim: place.name).fontWeight(.semibold)
                } else {
                    Text(placeholder).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
            }
            .font(.title3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Asks where you are on a ride. It lies over the ride's rows and is compared by the ride alone,
/// so the clock ticking under it doesn't rebuild the menu while it's open.
private struct StationMenu: View, Equatable {
    let ride: Run
    let index: Int
    let move: (Position) -> Void

    nonisolated static func == (old: StationMenu, new: StationMenu) -> Bool {
        old.ride == new.ride && old.index == new.index
    }

    var body: some View {
        Menu {
            Button("Waiting at \(name(0))") { move(Position(ride: index, seconds: nil)) }
            Section("Next stop") {
                ForEach(1..<ride.stations.count, id: \.self) { stop in
                    Button {
                        move(Position(ride: index, seconds: (ride.seconds[stop - 1] + ride.seconds[stop]) / 2))
                    } label: {
                        Text(verbatim: name(stop))
                    }
                }
            }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Where are you?")
    }

    private func name(_ stop: Int) -> String {
        Subway.shared.station(ride.stations[stop]).shortName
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
