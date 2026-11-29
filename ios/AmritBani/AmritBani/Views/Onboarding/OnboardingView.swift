import SwiftUI

struct OnboardingPage {
    let icon: String
    let title: String
    let subtitle: String
    let description: String
}

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = 0

    private let gold = Color(red: 0.95, green: 0.62, blue: 0.12)

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "drop.fill",
            title: "Welcome to AmritBani",
            subtitle: "Gurbani to read and to hear",
            description: "Read along while the paath plays. The line being recited lights up, so you never lose your place."
        ),
        OnboardingPage(
            icon: "play.circle.fill",
            title: "Play at every level",
            subtitle: "A shabad, a bani, a set or a whole book",
            description: "Tap Play on the morning Nitnem and it runs from Japji Sahib to Anand Sahib. Lock your phone and it keeps going. Next time, pick up where you stopped."
        ),
        OnboardingPage(
            icon: "slider.horizontal.3",
            title: "Your choices",
            subtitle: "Voice, translation and tradition",
            description: "Pick the voice you love and a translation in English, Hindi or Punjabi. Rehras, Chaupai, Kirtan Sohila and Aarti follow your tradition's length. Each choice sits on the bani's own screen."
        ),
        OnboardingPage(
            icon: "textformat.size",
            title: "Make it yours",
            subtitle: "Four themes, any size, any speed",
            description: "Choose a theme and a text size that suit your eyes. Slow the recitation down to learn, or speed it up once you know it."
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
            Text(page.subtitle)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(page.description)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .lineSpacing(4)
            Spacer()
            Spacer()
        }
        .padding()
    }
}
