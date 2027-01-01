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

    // The name at the top grows with the iPhone's text size like everything under it (it was a fixed size;
    // found in ShirdiVani's copy, Dec 5).
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 40
    @ScaledMetric(relativeTo: .title2) private var nameSize: CGFloat = 24
    @ScaledMetric(relativeTo: .title3) private var gurmukhiNameSize: CGFloat = 20

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: iconSize))
                        .foregroundStyle(theme.accentColor)
                    Text("AmritBani")
                        .font(.system(size: nameSize, weight: .bold, design: .serif))
                        .foregroundStyle(theme.primaryTextColor)
                    Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ")
                        .font(GurmukhiFont.font(size: gurmukhiNameSize))
                        .foregroundStyle(theme.secondaryTextColor)
                    Text("Version \(appVersion) (\(buildNumber))")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)

                divider
                section(String(localized: "About"), String(localized: "AmritBani is a free app for reading Gurbani while the paath plays. It has Sri Guru Granth Sahib Ji, the Dasam Granth and the daily banis. The line being recited is highlighted. There are no ads and no sign\u{2011}in. The app doesn't track you."))

                divider
                section(String(localized: "Gurbani text"), String(localized: "The Gurbani text comes from BaniDB. So do the Roman and Hindi letters, the translations and the pause marks. BaniDB is the Khalis Foundation's Gurbani database. AmritBani keeps the text exactly as BaniDB has it. Some lines in BaniDB type a vowel mark in an older order. The app draws those marks where the font needs them. The text itself doesn't change.") + (version.map { " " + String(localized: "This copy was fetched on \($0.dataVersion).") } ?? ""))
                linkRow(String(localized: "BaniDB"), url: "https://www.banidb.com")

                divider
                section(String(localized: "Recitations"), String(localized: "Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh recite the daily banis. Their recordings come from the Khalis Foundation. Master Darshan Singh Ji recites both books. His recordings come from archive.org. Prof Satnam Singh Sethi also recites Sri Guru Granth Sahib Ji. Bhai Manjit Singh Bedi sings Dukh Bhanjani Sahib. Their recordings come from SikhNet."))

                divider
                section(String(localized: "Font"), String(localized: "Gurbani is set in Sant Lipi. Shabad OS made this font for Gurbani and shares it under the SIL Open Font License."))

                divider
                section(String(localized: "Privacy"), String(localized: "AmritBani does not collect anything about you. Your settings, your place in each bani and your recordings stay on your phone. The app uses the internet for three things only: the reciters' recordings, today's Hukamnama, and the one-time download for Find by listening."))

                divider
                linkRow(String(localized: "Write to us: support@amritbani.app"), url: "mailto:support@amritbani.app")
            }
            .padding()
        }
        .background(theme.backgroundColor)
        .screenTitle("About", theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var divider: some View {
        Divider().background(theme.secondaryTextColor.opacity(0.3))
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title)
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            Text(verbatim: text)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryTextColor)
                .lineSpacing(3)
        }
    }

    private func linkRow(_ title: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(verbatim: title)
                    .font(.subheadline)
                    .foregroundStyle(theme.accentColor)
                Spacer()
                Image(systemName: "arrow.up.right.square")
                    .font(.caption)
                    .foregroundStyle(theme.accentColor)
            }
            // The whole row is the tap area, at least 44 points tall (the sweep found BaniDB's at 18).
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
    }
}
