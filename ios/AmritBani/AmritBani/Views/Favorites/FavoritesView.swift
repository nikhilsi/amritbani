import SwiftUI

/// What the listener has kept, behind the heart: favorite lines, the newest first (spec 3.8), and their own
/// recordings (#804, Nikhil's idea of Dec 31, 2026: the two lists are alike). Home's My recordings row opens it on the
/// recordings.
struct FavoritesView: View {
    enum Side { case favorites, recordings }

    let dataService: DataService
    let playback: PlaybackService
    @Bindable var settings: AppSettings
    let theme: AppTheme
    @State private var side: Side
    @Environment(FamilyVoiceStore.self) private var family
    @Environment(KirtanModelStore.self) private var model
    @Environment(\.navigateTo) private var navigateTo
    @Environment(\.dynamicTypeSize) private var typeSize

    init(dataService: DataService, playback: PlaybackService, settings: AppSettings, theme: AppTheme, start: Side) {
        self.dataService = dataService
        self.playback = playback
        self.settings = settings
        self.theme = theme
        _side = State(initialValue: start)
    }

    /// The favorites whose lines are in the data.
    private var shownFavorites: [Int] { settings.favoriteLines.filter { dataService.line(id: $0) != nil } }

    var body: some View {
        VStack(spacing: 0) {
            // One above the other at the largest text sizes, where side by side broke "recordings" in two.
            let sides = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            sides {
                half(.favorites, String(localized: "Favorites"))
                half(.recordings, String(localized: "My recordings"))
            }
            .background(RoundedRectangle(cornerRadius: 10).fill(theme.cardBackgroundColor))
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 6)
            .frame(maxWidth: 720)
            switch side {
            case .favorites: favorites
            case .recordings: recordings
            }
        }
        .frame(maxWidth: .infinity)
        .background(theme.backgroundColor)
        .screenTitle(side == .favorites ? "Favorites" : "My recordings", theme: theme)
    }

    private func half(_ s: Side, _ label: String) -> some View {
        Button { side = s } label: {
            Text(verbatim: label)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(side == s ? theme.onAccentColor : theme.primaryTextColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 10).fill(side == s ? theme.accentColor : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(side == s ? .isSelected : [])
        .accessibilityIdentifier(s == .favorites ? "kept.favorites" : "kept.recordings")
    }

    // MARK: Favorites

    @ViewBuilder
    private var favorites: some View {
        if shownFavorites.isEmpty {
            nothing("heart", "No favorites yet", "Touch and hold any line. Then tap Add to Favorites.")
        } else {
            List {
                ForEach(shownFavorites, id: \.self) { id in
                    if dataService.index?.locate(id) != nil {
                        NavigationLink(value: Route.line(id)) {
                            LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                        }
                    } else {
                        // A line only in a bani (a heading BaniDB keeps outside the books): shown, not opened.
                        LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                    }
                }
                .onDelete { offsets in
                    // By line, not by place: the list shown can skip lines missing from the data (review finding 2).
                    let gone = Set(offsets.map { shownFavorites[$0] })
                    settings.favoriteLines.removeAll { gone.contains($0) }
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
            .scrollContentBackground(.hidden)
        }
    }

    // MARK: My recordings

    /// The newest first, banis and shabads together.
    @ViewBuilder
    private var recordings: some View {
        if family.recordings.isEmpty {
            nothing("mic", "No recordings yet", "In Find by listening, tap Record next to the shabad.")
        } else {
            List {
                Section {
                    ForEach(family.recordings.sorted { $0.added > $1.added }) { r in
                        HStack(spacing: 4) {
                            Button { open(r) } label: { row(r) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: spoken(r)))
                                .accessibilityIdentifier("recordings.row")
                            RecordingMenu(recording: r, dataService: dataService, playback: playback, settings: settings, theme: theme)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 6))
                    }
                } footer: {
                    Text("Your recordings stay on this \(UIDevice.current.model) and in its iCloud backup.")
                        .foregroundStyle(theme.secondaryTextColor)   // the system gray is under 4.5:1 on the light themes
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func row(_ r: FamilyVoiceStore.Recording) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "play.circle.fill")
                .font(.title)
                .foregroundStyle(theme.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: r.name)
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                Group {
                    Text(verbatim: dataService.title(of: r))
                        .lineLimit(2)
                        .accessibilityIdentifier("line.preview")   // two lines at most, on purpose: tapping opens it
                    Text(verbatim: [dataService.place(of: r), RecordingWords.length(r.duration)].compactMap { $0 }.joined(separator: ", "))
                    if let status = RecordingWords.status(r, model: model.state) { Text(status) }
                }
                .font(.footnote)
                .foregroundStyle(theme.secondaryTextColor)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    /// For VoiceOver, which says what the tap does first (#804 review, finding 9).
    private func spoken(_ r: FamilyVoiceStore.Recording) -> String {
        [String(localized: "Play"), r.name, dataService.title(of: r), dataService.place(of: r), RecordingWords.length(r.duration),
         RecordingWords.status(r, model: model.state)].compactMap { $0 }.joined(separator: ". ")
    }

    /// A shabad's opens on its own screen and plays. A bani's opens the bani, playing in that voice.
    private func open(_ r: FamilyVoiceStore.Recording) {
        guard r.shabad == nil else {
            navigateTo(.recording(r.track, play: true))
            return
        }
        settings.preferredVoices[String(r.bani)] = r.voiceId
        if playback.now?.track.track == r.track, playback.setKey == nil {
            if !playback.isPlaying { playback.play() }
        } else {
            // From the place saved in the bani, as Play on its own screen does (#804 review, finding 5).
            let entries = dataService.timing(track: r.track)
            let at = playback.places.place(forBani: r.bani).map { PlaybackLogic.resumeTime(place: $0, track: r.track, entries: entries) } ?? 0
            playback.load(track: family.audioTrack(r), baseURL: dataService.audio?.baseUrl ?? "", timing: entries,
                          baniId: r.bani, title: dataService.title(of: r), startAt: at, autoplay: true)
        }
        navigateTo(.bani(r.bani))
    }

    private func nothing(_ icon: String, _ title: LocalizedStringKey, _ how: LocalizedStringKey) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 44))
                .foregroundStyle(theme.secondaryTextColor)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            Text(how)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
