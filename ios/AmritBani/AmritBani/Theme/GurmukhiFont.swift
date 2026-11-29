import CoreText
import SwiftUI
import UIKit

/// Sant Lipi, a Unicode font made for Gurbani (Shabad OS, SIL Open Font License 1.1). It draws the rare
/// marks in the text, such as udaat (U+0A51) and yakash (U+0A75), which some system fonts don't (spec 3.2).
///
/// It is a variable font whose weight axis runs 100 to 900 with a default of 100, too thin to read,
/// so every use asks for a weight explicitly.
enum GurmukhiFont {
    static let family = "Sant Lipi"
    static let regular: CGFloat = 400
    private static let weightAxis = 0x7767_6874   // 'wght'

    /// Registers the bundled font for this process. Call once at launch.
    static func register() {
        guard let url = Bundle.main.url(forResource: "SantLipi-VF", withExtension: "ttf") else {
            #if DEBUG
            print("GurmukhiFont: SantLipi-VF.ttf is missing from the bundle")
            #endif
            return
        }
        var error: Unmanaged<CFError>?
        if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
            #if DEBUG
            print("GurmukhiFont: registration failed: \(String(describing: error?.takeRetainedValue()))")
            #endif
        }
    }

    static func uiFont(size: CGFloat, weight: CGFloat = regular) -> UIFont {
        let variation = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = UIFontDescriptor(fontAttributes: [.family: family, variation: [weightAxis: weight]])
        return UIFont(descriptor: descriptor, size: size)
    }

    static func font(size: CGFloat, weight: CGFloat = regular) -> Font {
        Font(uiFont(size: size, weight: weight))
    }
}
