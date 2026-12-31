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
            title: String(localized: "Following along"),
            description: String(localized: "Open a bani or an ang and tap Play. The line being recited is highlighted. The page moves with it. Tap any line to play from there. Turn off Follow to read on your own. The highlight stops and the page stays still.")
        ),
        // #689: Nikhil approved this text on Dec 1, 2026.
        HelpItem(
            icon: "waveform",
            title: String(localized: "Find by listening"),
            description: String(localized: "Tap Find by listening on the home screen while kirtan is playing near you. After a few seconds AmritBani shows the shabads it may be. Tap the one being sung to open it. The first time, it downloads 128 MB over Wi-Fi.")
        ),
        // #645: Nikhil approved this text on Dec 1, 2026.
        HelpItem(
            icon: "graduationcap",
            title: String(localized: "Learn"),
            description: String(localized: "Tap Learn near Play. Listen to a line, recite it, and see which words were right. Then say it once more from memory. Learn remembers where you stopped. To start anywhere, hold a line and choose Learn from here.")
        ),
        // #667: Nikhil approved this text on Dec 1, 2026.
        HelpItem(
            icon: "person.wave.2",
            title: String(localized: "Family voices"),
            description: String(localized: "In a bani, tap the voice name and choose Add a family voice. Record someone in your family, or choose a recording you have. AmritBani lights up each line as they recite.")
        ),
        // #804: Nikhil approved this text on Dec 31, 2026.
        HelpItem(
            icon: "mic",
            title: String(localized: "My recordings"),
            description: String(localized: "When Find by listening finds the shabad, tap Record. Or touch and hold a line on any page and tap Record this shabad. Your recordings are behind the heart at the top.")
        ),
        // #673: Nikhil approved this text on Dec 1, 2026.
        HelpItem(
            icon: "text.word.spacing",
            title: String(localized: "Highlight each word"),
            description: String(localized: "While the paath plays, the word being recited is highlighted inside its line. You can turn this off in Settings.")
        ),
        HelpItem(
            icon: "sunrise",
            title: String(localized: "Sets"),
            description: String(localized: "Morning plays Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib and Anand Sahib one after another. Evening is Rehras Sahib. Night is Kirtan Sohila. For hard times has Dukh Bhanjani Sahib. For peace has Sukhmani Sahib.")
        ),
        HelpItem(
            icon: "books.vertical",
            title: String(localized: "The whole books"),
            description: String(localized: "Play all on Sri Guru Granth Sahib Ji or the Dasam Granth starts a Sehaj Paath. Continue picks up at your ang and line. On any ang, Play starts from there. The page turns with the paath.")
        ),
        HelpItem(
            icon: "person.2",
            title: String(localized: "Reciters"),
            description: String(localized: "Tap Voice under the player to choose another reciter. The gear at the top right has the same choice. AmritBani remembers it for each bani.")
        ),
        HelpItem(
            icon: "speedometer",
            title: String(localized: "Speed"),
            description: String(localized: "Tap 1x in the player. Choose any speed from 0.25x to 2x. The voice keeps its pitch.")
        ),
        HelpItem(
            icon: "character.book.closed",
            title: String(localized: "Letters and translations"),
            description: String(localized: "The gear on any bani or ang turns on Roman letters, Hindi letters and Punjabi word meanings. It also picks the translation. The choices are English, Hindi, Punjabi or none.")
        ),
        HelpItem(
            icon: "pause.circle",
            title: String(localized: "Pause marks"),
            description: String(localized: "Some words in the Gurmukhi are colored. They show where to pause when reading aloud. You can turn the colors off with the gear.")
        ),
        HelpItem(
            icon: "ruler",
            title: String(localized: "Your tradition's length"),
            description: String(localized: "Traditions recite Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at different lengths. AmritBani starts with the SGPC length. Change it with the gear on the bani or in Settings.")
        ),
        HelpItem(
            icon: "arrow.left.and.right",
            title: String(localized: "Turning pages"),
            description: String(localized: "On an ang or a Dasam Granth page, swipe sideways. You can also use the buttons at the bottom.")
        ),
        HelpItem(
            icon: "magnifyingglass",
            title: String(localized: "Search"),
            description: String(localized: "Tap the search bar on the home screen. Type the first letter of each word, like ssnh. You can also search Roman words or English. Search works without the internet.")
        ),
        HelpItem(
            icon: "heart",
            title: String(localized: "Favorites and sharing"),
            description: String(localized: "Touch and hold any line. Add it to Favorites or share it as a picture. The heart at the top right opens your Favorites.")
        ),
        HelpItem(
            icon: "calendar",
            title: String(localized: "Today's Hukamnama"),
            description: String(localized: "The home screen shows today's Hukamnama from Sri Harmandir Sahib. It follows the date in Amritsar. AmritBani keeps the last one. It shows without the internet too.")
        ),
        HelpItem(
            icon: "arrow.down.circle",
            title: String(localized: "Without the internet"),
            description: String(localized: "A recording is kept on your phone after it first plays. It then plays without the internet. Downloads in Settings keeps a reciter or a whole book.")
        ),
        HelpItem(
            icon: "bookmark",
            title: String(localized: "Continue"),
            description: String(localized: "AmritBani remembers your place in each bani, set and book. The home screen shows the last one under Continue.")
        ),
        HelpItem(
            icon: "house",
            title: String(localized: "Going home"),
            description: String(localized: "Tap the house at the top left of any screen.")
        ),
        HelpItem(
            icon: "paintpalette",
            title: String(localized: "Themes and text size"),
            description: String(localized: "There are four themes. They are Sattva (light), Parchment (warm), Dusk (dark) and Lotus (saffron). Set the text size in Settings or with the gear. AmritBani also follows your phone's text size.")
        ),
        HelpItem(
            icon: "envelope",
            title: String(localized: "Questions"),
            description: String(localized: "Write to support@amritbani.app.")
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
        .screenTitle("Help", theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}
