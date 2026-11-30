import SwiftUI

struct HelpItem {
    let icon: String
    let title: String
    let description: String
}

/// How each part of the app works. Entries are added as each build step lands.
struct HelpView: View {
    let theme: AppTheme

    // Nikhil approved this text on Nov 29, 2026 (docs/app-text-review-2.json, card B7).
    private let items: [HelpItem] = [
        HelpItem(
            icon: "play.circle",
            title: "Following along",
            description: "Open a bani or an ang and tap Play. The line being recited is highlighted. The page moves with it. Tap any line to play from there. Turn off Follow to read ahead."
        ),
        HelpItem(
            icon: "sunrise",
            title: "Sets",
            description: "Morning plays Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib and Anand Sahib one after another. Evening is Rehras Sahib. Night is Kirtan Sohila. For hard times has Dukh Bhanjani Sahib. For peace has Sukhmani Sahib."
        ),
        HelpItem(
            icon: "books.vertical",
            title: "The whole books",
            description: "Play all on Sri Guru Granth Sahib Ji or the Dasam Granth starts a Sehaj Paath. Continue picks up at your ang and line. On any ang, Play starts from there. The page turns with the paath."
        ),
        HelpItem(
            icon: "person.2",
            title: "Reciters",
            description: "Tap Voice under the player to choose another reciter. The gear at the top right has the same choice. AmritBani remembers it for each bani."
        ),
        HelpItem(
            icon: "speedometer",
            title: "Speed",
            description: "Tap 1x in the player. Choose any speed from 0.25x to 2x. The voice keeps its pitch."
        ),
        HelpItem(
            icon: "character.book.closed",
            title: "Letters and translations",
            description: "The gear on any bani or ang turns on Roman letters, Hindi letters and Punjabi word meanings. It also picks the translation. The choices are English, Hindi, Punjabi or none."
        ),
        HelpItem(
            icon: "pause.circle",
            title: "Pause marks",
            description: "Small marks in the Gurmukhi show where to pause when reading aloud. You can hide them with the gear."
        ),
        HelpItem(
            icon: "ruler",
            title: "Your tradition's length",
            description: "Traditions recite Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at different lengths. AmritBani starts with the SGPC length. Change it with the gear on the bani or in Settings."
        ),
        HelpItem(
            icon: "arrow.left.and.right",
            title: "Turning pages",
            description: "On an ang or a Dasam Granth page, swipe sideways. You can also use the buttons at the bottom."
        ),
        HelpItem(
            icon: "magnifyingglass",
            title: "Search",
            description: "Tap the search bar on the home screen. Type the first letter of each word, like ssnh. You can also search Roman words or English. Search works without the internet."
        ),
        HelpItem(
            icon: "heart",
            title: "Favorites and sharing",
            description: "Touch and hold any line. Add it to Favorites or share it as a picture. The heart at the top right opens your Favorites."
        ),
        HelpItem(
            icon: "calendar",
            title: "Today's Hukamnama",
            description: "The home screen shows today's Hukamnama from Sri Harmandir Sahib. It follows the date in Amritsar. AmritBani keeps the last one. It shows without the internet too."
        ),
        HelpItem(
            icon: "arrow.down.circle",
            title: "Without the internet",
            description: "A recording is kept on your phone after it first plays. It then plays without the internet. Downloads in Settings keeps a reciter or a whole book."
        ),
        HelpItem(
            icon: "bookmark",
            title: "Continue",
            description: "AmritBani remembers your place in each bani, set and book. The home screen shows the last one under Continue."
        ),
        HelpItem(
            icon: "house",
            title: "Going home",
            description: "Tap the house at the top left of any screen."
        ),
        HelpItem(
            icon: "paintpalette",
            title: "Themes and text size",
            description: "There are four themes. They are Sattva (light), Parchment (warm), Dusk (dark) and Lotus (saffron). Set the text size in Settings or with the gear. AmritBani also follows your phone's text size."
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
