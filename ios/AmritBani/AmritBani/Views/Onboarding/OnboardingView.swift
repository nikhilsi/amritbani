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
            description: "Read Gurbani while the paath plays. The line being recited is highlighted. Sri Guru Granth Sahib Ji and the Dasam Granth are both on your phone and work without internet. It's free. There are no ads and no sign\u{2011}in."
        ),
        OnboardingPage(
            icon: "play.circle.fill",
            title: "Nitnem",
            description: "Tap Play on Morning and it runs from Japji Sahib to Anand Sahib. You can lock your phone. Next time it starts where you left off."
        ),
        OnboardingPage(
            icon: "gearshape.fill",
            title: "Settings",
            description: "Choose the reciter, and a translation in English, Hindi or Punjabi. Set the length your tradition uses for Rehras Sahib, Chaupai Sahib and Kirtan Sohila. The paath can play slower or faster. Text size and color themes are there too."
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
                    .foregroundStyle(.white)
                    .cornerRadius(14)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)

            if currentPage < pages.count - 1 {
                Button("Skip") {
                    onComplete()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.bottom, 20)
            } else {
                Spacer()
                    .frame(height: 40)
            }
        }
        .background(Color(.systemBackground))
    }
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    let tint: Color

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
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
            Spacer()
            Spacer()
        }
        .padding()
    }
}
