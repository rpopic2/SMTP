import SwiftUI

extension SubwayLine {
    var name: LocalizedStringKey {
        switch self {
        case .line1: "Line 1"
        case .line2: "Line 2"
        case .line3: "Line 3"
        case .line4: "Line 4"
        case .line5: "Line 5"
        case .line6: "Line 6"
        case .line7: "Line 7"
        case .line8: "Line 8"
        case .line9: "Line 9"
        case .gtxA: "GTX-A"
        case .gyeonguiJungang: "Gyeongui–Jungang Line"
        case .airport: "Airport Railroad"
        case .gyeongchun: "Gyeongchun Line"
        case .suinBundang: "Suin–Bundang Line"
        case .sinbundang: "Sinbundang Line"
        case .gyeonggang: "Gyeonggang Line"
        case .uiSinseol: "Ui–Sinseol Line"
        case .seohae: "Seohae Line"
        case .sillim: "Sillim Line"
        }
    }

    var color: Color {
        switch self {
        case .line1: Color(hex: 0x0052A4)
        case .line2: Color(hex: 0x00A84D)
        case .line3: Color(hex: 0xEF7C1C)
        case .line4: Color(hex: 0x00A5DE)
        case .line5: Color(hex: 0x996CAC)
        case .line6: Color(hex: 0xCD7C2F)
        case .line7: Color(hex: 0x747F00)
        case .line8: Color(hex: 0xE6186C)
        case .line9: Color(hex: 0xBDB092)
        case .gtxA: Color(hex: 0x9A6292)
        case .gyeonguiJungang: Color(hex: 0x77C4A3)
        case .airport: Color(hex: 0x0090D2)
        case .gyeongchun: Color(hex: 0x0C8E72)
        case .suinBundang: Color(hex: 0xFABE00)
        case .sinbundang: Color(hex: 0xD4003B)
        case .gyeonggang: Color(hex: 0x003DA5)
        case .uiSinseol: Color(hex: 0xB0CE18)
        case .seohae: Color(hex: 0x81A914)
        case .sillim: Color(hex: 0x6789CA)
        }
    }
}

private extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension Pace {
    var name: LocalizedStringKey {
        switch self {
        case .normal: "Walk"
        case .fast: "Walk fast"
        case .run: "Run"
        }
    }

    var symbol: String {
        switch self {
        case .normal: "figure.walk"
        case .fast: "figure.walk.motion"
        case .run: "figure.run"
        }
    }
}

/// "4:12"
func minutesAndSeconds(_ seconds: Int) -> String {
    Duration.seconds(max(0, seconds)).formatted(.time(pattern: .minuteSecond))
}

extension Date {
    /// "8:14 AM"
    var clock: String { formatted(date: .omitted, time: .shortened) }
}

extension Moment {
    /// "8:14 AM", or "~8:14 AM" for an estimate.
    var clock: String { (isEstimate ? "~" : "") + time.clock }
}
