import SwiftUI

struct FontSizeView: View {
    @Bindable var settings: AppSettings
    let theme: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Font size")
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)

            HStack {
                Text("ੳ")
                    .font(GurmukhiFont.font(size: 15))
                    .foregroundStyle(theme.secondaryTextColor)
                Slider(value: $settings.fontSize, in: 16...34, step: 1)
                    .tint(theme.accentColor)
                    .accessibilityLabel("Font size")
                    .accessibilityValue(String(localized: "\(Int(settings.fontSize)) points"))
                Text("ੳ")
                    .font(GurmukhiFont.font(size: 30))
                    .foregroundStyle(theme.secondaryTextColor)
            }

            Text("ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥")
                .font(GurmukhiFont.font(size: settings.scaledFontSize))
                .foregroundStyle(theme.primaryTextColor)
            Text(String(localized: "Preview at \(Int(settings.fontSize)) points"))
                .font(.caption)
                .foregroundStyle(theme.secondaryTextColor)
        }
    }
}
