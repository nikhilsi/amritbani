import SwiftUI

struct OnboardingPage {
    let icon: String
    let title: String
    let description: String
}

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = OnboardingView.startPage

    /// Test aid for debug builds: launch with "-ABOnboardingPage 2" to open on the third screen.
    private static var startPage: Int {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-ABOnboardingPage"), i + 1 < args.count, let n = Int(args[i + 1]) { return n }
        #endif
        return 0
    }

    private let gold = Color(red: 0.95, green: 0.62, blue: 0.12)

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "drop.fill",
            title: "AmritBani",
            description: String(localized: "Read Gurbani while the paath plays. The line being recited is highlighted. Sri Guru Granth Sahib Ji and the Dasam Granth are both on your phone. Reading works without internet. It's free. There are no ads and no sign\u{2011}in.")
        ),
        OnboardingPage(
            icon: "play.circle.fill",
            title: String(localized: "Nitnem"),
            description: String(localized: "Tap Morning and then Play all. It plays from Japji Sahib through Anand Sahib. You can lock your phone while it plays. Next time it starts where you stopped.")
        ),
        OnboardingPage(
            icon: "gearshape.fill",
            title: String(localized: "Settings"),
            description: String(localized: "The gear at the top right of a bani holds your choices. Pick a reciter and a translation in English, Hindi or Punjabi. Set your tradition's length for Rehras Sahib and other banis. Text size and themes are in Settings on the home screen.")
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $currentPage) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                    OnboardingPageView(page: page, tint: gold)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(action: {
                if currentPage < pages.count - 1 {
                    withAnimation { currentPage += 1 }
                } else {
                    onComplete()
                }
            }) {
                Text(currentPage < pages.count - 1 ? "Next" : "Get started")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(gold)
                    .foregroundStyle(.black)      // white on this gold failed contrast (breaker finding 9)
                    .cornerRadius(14)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)

            // A full-size tap area, and darker than the system gray (about 3.4:1 on white; found in
            // ShirdiVani's copy, Dec 5). On the last page it's there but hidden, so the button above stays
            // put at every text size (review, Dec 6).
            let last = currentPage == pages.count - 1
            Button {
                onComplete()
            } label: {
                Text("Skip")
                    .font(.subheadline)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Color.primary.opacity(0.7))
            .padding(.bottom, 4)
            .opacity(last ? 0 : 1)
            .disabled(last)
            .accessibilityHidden(last)
        }
        .background(Color(.systemBackground))
    }
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    let tint: Color

    var body: some View {
        // Scrolls, so the words aren't cut off at the largest text sizes (breaker finding 8). At least a page
        // tall, so at normal sizes it sits where it did, not at the top (review finding 9).
        GeometryReader { proxy in
        ScrollView {
        VStack(spacing: 20) {
            Spacer(minLength: 24)
            Image(systemName: page.icon)
                .font(.system(size: 64))
                .foregroundStyle(tint)
                .padding(.bottom, 8)
            Text(page.title)
                .font(.title)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
            Text(page.description)
                .font(.title3)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .frame(maxWidth: 560)
                .padding(.horizontal, 24)
            Spacer(minLength: 24)
            Spacer(minLength: 0)       // two below, one above: the text sits about a third of the way down
        }
        .padding()
        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
        }
    }
}
