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
        case .gyeonguiJungang: "Gyeongui–Jungang Line"
        case .airport: "Airport Railroad"
        case .gyeongchun: "Gyeongchun Line"
        case .suinBundang: "Suin–Bundang Line"
        case .sinbundang: "Sinbundang Line"
        case .gyeonggang: "Gyeonggang Line"
        case .seohae: "Seohae Line"
        case .uiSinseol: "Ui–Sinseol Line"
        case .sillim: "Sillim Line"
        case .gtxA: "GTX-A"
        case .gimpoGold: "Gimpo Goldline"
        case .everLine: "EverLine"
        case .uijeongbu: "U Line"
        }
    }
}
