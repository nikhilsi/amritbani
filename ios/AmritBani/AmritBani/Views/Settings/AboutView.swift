import SwiftUI

struct AboutView: View {
    let theme: AppTheme
    let version: DataVersion?

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(theme.accentColor)
                    Text("AmritBani")
                        .font(.system(size: 24, weight: .bold, design: .serif))
                        .foregroundStyle(theme.primaryTextColor)
                    Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ")
                        .font(GurmukhiFont.font(size: 20))
                        .foregroundStyle(theme.secondaryTextColor)
                    Text("Version \(appVersion) (\(buildNumber))")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)

                divider
                section("About", "AmritBani is a free Gurbani app. Read Sri Guru Granth Sahib Ji, the Dasam Granth and the daily banis while the paath plays. The line being recited lights up as you listen. No ads, no accounts, no tracking.")

                divider
                section("Gurbani text", "Gurmukhi, Roman and Hindi letters, translations and pause marks come from BaniDB, the Gurbani database of the Khalis Foundation. The text is shown exactly as BaniDB has it.\(version.map { " This copy was fetched on \($0.dataVersion)." } ?? "")")
                linkRow("BaniDB", url: "https://www.banidb.com")

                divider
                section("Recitations", "The daily banis are recited by Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh, from the Khalis Foundation. The whole books are recited by Master Darshan Singh Ji, and Sri Guru Granth Sahib Ji also by Prof Satnam Singh Sethi. Dukh Bhanjani Sahib is by Bhai Manjit Singh Bedi.")

                divider
                section("Font", "Gurbani is set in Sant Lipi, made for Gurbani by Shabad OS and shared under the SIL Open Font License.")

                divider
                section("Privacy", "AmritBani collects no personal data. Your settings and places stay on your device. The app goes online only to fetch today's Hukamnama and to download recordings. Learn listens on your device, and the audio is never saved or sent.")

                divider
                linkRow("Write to us: support@amritbani.app", url: "mailto:support@amritbani.app")
            }
            .padding()
        }
        .background(theme.backgroundColor)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var divider: some View {
        Divider().background(theme.secondaryTextColor.opacity(0.3))
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryTextColor)
                .lineSpacing(3)
        }
    }

    private func linkRow(_ title: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(theme.accentColor)
                Spacer()
                Image(systemName: "arrow.up.right.square")
                    .font(.caption)
                    .foregroundStyle(theme.accentColor)
            }
        }
        .accessibilityLabel(title)
    }
}
