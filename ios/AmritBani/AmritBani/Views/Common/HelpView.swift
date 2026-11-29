import SwiftUI

struct HelpItem {
    let icon: String
    let title: String
    let description: String
}

/// How each part of the app works. Entries are added as each build step lands.
struct HelpView: View {
    let theme: AppTheme

    private let items: [HelpItem] = [
        HelpItem(
            icon: "sunrise",
            title: "Sets",
            description: "The Morning set runs Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib and Anand Sahib back to back. Evening is Rehras Sahib, Night is Kirtan Sohila. For hard times holds Dukh Bhanjani Sahib, and For peace holds Sukhmani Sahib."
        ),
        HelpItem(
            icon: "books.vertical",
            title: "The books",
            description: "Read Sri Guru Granth Sahib Ji by raag and by ang, and the Dasam Granth by composition and page. Every page is on your phone, so it works without the internet."
        ),
        HelpItem(
            icon: "character.book.closed",
            title: "Letters and translations",
            description: "Under each line you can show Roman letters, Hindi letters and one translation in English, Hindi or Punjabi. Turn them on or off in Settings."
        ),
        HelpItem(
            icon: "pause.circle",
            title: "Pause marks",
            description: "Small marks in the Gurmukhi show where to pause when reading aloud. Hide them in Settings if you prefer the plain text."
        ),
        HelpItem(
            icon: "ruler",
            title: "Tradition length",
            description: "Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti are recited at different lengths in different traditions. AmritBani starts with the SGPC length. Pick yours in Settings."
        ),
        HelpItem(
            icon: "paintpalette",
            title: "Themes and text size",
            description: "Settings has four themes: Sattva (light), Parchment (warm), Dusk (dark) and Lotus (saffron). The text size slider runs from small to large, and the app follows your phone's text size too."
        ),
        HelpItem(
            icon: "envelope",
            title: "Questions",
            description: "Write to support@amritbani.app."
        )
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("How AmritBani works")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.primaryTextColor)
                    .padding(.bottom, 4)

                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: item.icon)
                            .font(.title3)
                            .foregroundStyle(theme.accentColor)
                            .frame(width: 32, alignment: .center)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(.headline)
                                .foregroundStyle(theme.primaryTextColor)
                            Text(item.description)
                                .font(.subheadline)
                                .foregroundStyle(theme.secondaryTextColor)
                                .lineSpacing(3)
                        }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding()
        }
        .background(theme.backgroundColor)
        .navigationTitle("Help")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}
