import XCTest
import UIKit

/// Rules the accessibility audits share (WalkThroughTests and SweepTests), Dec 5, #714.
extension XCUIApplication {
    /// Whether the element is page content passing under a bar or off the screen, which the audit measures
    /// against the bar. At the top: reaching up under the top bar. At the bottom: reaching into the player or
    /// the search field, or the 16 points above them where iOS fades the page out. Only a bar that can be
    /// tapped counts, so the page's player behind an open panel doesn't hide the panel's own rows (review,
    /// Dec 5). An element in a bar's own accessibility tree is never skipped.
    func isUnderABar(_ element: XCUIElement) -> Bool {
        let frame = element.frame
        let window = windows.firstMatch.frame
        let topBar = navigationBars.firstMatch
        let lowerBars = [descendants(matching: .any)["player.bar"], searchFields.firstMatch]
        // On a bar means inside its accessibility tree, not just within its frame: a page line scrolled under
        // the player lies within the player's frame but isn't part of it.
        let onABar = ([topBar] + lowerBars).contains { bar in
            bar.exists && (element.label.isEmpty
                ? bar.frame.contains(frame)
                : bar.descendants(matching: .any).matching(NSPredicate(format: "label == %@", element.label)).firstMatch.exists)
        }
        if onABar { return false }
        if frame.minY < window.minY || frame.maxY > window.maxY { return true }
        if topBar.exists && topBar.isHittable && frame.minY < topBar.frame.maxY { return true }
        return lowerBars.contains { bar in
            bar.exists && bar.isHittable && frame.maxY > bar.frame.minY - 16
        }
    }

    /// The contrast of the element's text as drawn, from the screenshot, or nil when it can't be measured.
    /// Apple's audit misreads text on iOS 26 see-through glass (the Options panel, Dec 5: flagged at what the
    /// pixels show as 5:1 to 14:1), so a contrast issue counts only when this agrees. On the strict side
    /// (review, Dec 5): only text is measured, never a whole row; for a button or row it's the faintest of
    /// the texts inside it. In each text's frame, the largest group of colors is what's behind the text, and the
    /// text's contrast is what the most different 0.5% of the pixels reach.
    func contrastOnScreen(of element: XCUIElement, in screenshot: XCUIScreenshot) -> Double? {
        var texts = element.elementType == .staticText ? [element] : element.staticTexts.allElementsBoundByIndex
        // A button whose label is one text has no text inside it to measure: measure the button.
        if texts.isEmpty && element.elementType == .button && !element.label.isEmpty { texts = [element] }
        let ratios = texts.map { textContrast($0.frame, in: screenshot) }
        guard !ratios.isEmpty, !ratios.contains(where: { $0 == nil }) else { return nil }
        return ratios.compactMap { $0 }.min()
    }

    private func textContrast(_ frame: CGRect, in screenshot: XCUIScreenshot) -> Double? {
        let image = screenshot.image
        guard let cg = image.cgImage, image.size.width > 0 else { return nil }
        let scale = CGFloat(cg.width) / image.size.width       // points to pixels, from the image itself
        let rect = CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale)
            .integral.intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard !rect.isEmpty, let crop = cg.cropping(to: rect) else { return nil }
        let w = crop.width, h = crop.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        // What's behind the text: the largest group of colors (16 steps a channel), by its average.
        var groups: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
            let key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4)
            let old = groups[key] ?? (0, 0, 0, 0)
            groups[key] = (old.count + 1, old.r + r, old.g + g, old.b + b)
        }
        guard let background = groups.values.max(by: { $0.count < $1.count }) else { return nil }
        func channel(_ value: Double) -> Double {
            let x = value / 255
            return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
            0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
        }
        let n = Double(background.count)
        let behind = luminance(Double(background.r) / n, Double(background.g) / n, Double(background.b) / n)
        // The text: the pixels that differ most from it. Take the contrast that the most different 0.5% of the
        // frame reach (at least 20 pixels), so the text's own core decides and a stray pixel doesn't. Grouping
        // the text's colors too misread glass and wide headings (second review and the run after, Dec 5).
        var ratios: [Double] = []
        ratios.reserveCapacity(w * h)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let l = luminance(Double(pixels[i]), Double(pixels[i + 1]), Double(pixels[i + 2]))
            ratios.append((max(l, behind) + 0.05) / (min(l, behind) + 0.05))
        }
        ratios.sort(by: >)
        let k = min(ratios.count - 1, max(20, ratios.count / 200))
        return ratios[k]
    }

    /// Whether the element is the system's own screen title. The app draws its title itself, shrinking to fit
    /// (screenTitle), and leaves the system's in place, not drawn, for VoiceOver and the back button. The audit
    /// still measures that one, as cut off or not growing with the text size, though no one sees it (Dec 5).
    func isSystemTitle(_ element: XCUIElement) -> Bool {
        guard element.elementType == .staticText, !element.label.isEmpty else { return false }
        // Any top bar: an open panel (Find by listening, Options) has its own over the page's.
        return navigationBars.allElementsBoundByIndex.contains { bar in
            element.label == bar.identifier && bar.frame.insetBy(dx: -1, dy: -1).contains(element.frame)
        }
    }

    /// Whether the element sits inside any element with this test name.
    func isInside(_ element: XCUIElement, identifier: String) -> Bool {
        let frame = element.frame
        return descendants(matching: .any).matching(identifier: identifier).allElementsBoundByIndex
            .contains { $0.frame.insetBy(dx: -1, dy: -1).contains(frame) }
    }
}
