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
                section("About", "AmritBani is a free app for reading Gurbani while the paath plays. It has Sri Guru Granth Sahib Ji, the Dasam Granth and the daily banis. The line being recited is highlighted. There are no ads and no sign-in. The app doesn't track you.")

                divider
                section("Gurbani text", "The Gurmukhi, the Roman and Hindi letters, the translations and the pause marks come from BaniDB. BaniDB is the Khalis Foundation's Gurbani database. AmritBani keeps the text exactly as BaniDB has it. Where BaniDB writes a vowel mark in an older typing order, the app draws the mark where the font needs it, without changing the text.\(version.map { " This copy was fetched on \($0.dataVersion)." } ?? "")")
                linkRow("BaniDB", url: "https://www.banidb.com")

                divider
                section("Recitations", "The daily banis are recited by Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh, from the Khalis Foundation. Master Darshan Singh Ji recites both books, from archive.org. Prof Satnam Singh Sethi also recites Sri Guru Granth Sahib Ji, and Bhai Manjit Singh Bedi recites Dukh Bhanjani Sahib, both from SikhNet.")

                divider
                section("Font", "Gurbani is set in Sant Lipi. Shabad OS made this font for Gurbani and shares it under the SIL Open Font License.")

                divider
                section("Privacy", "AmritBani doesn't collect personal data. Your settings and your place in each bani stay on your phone. The app goes online only for today's Hukamnama and to download recordings. Learn listens to you on the phone itself. Your voice is never saved or sent.")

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
