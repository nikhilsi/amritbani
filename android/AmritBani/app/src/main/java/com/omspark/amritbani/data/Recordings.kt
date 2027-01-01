package com.omspark.amritbani.data

import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.logic.Place
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.player.Playback
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.state.TraditionLength

/** Names and recordings by bani, length and voice, for the screens and the player: the rest of iOS's DataService.swift. */
class Recordings(private val app: AmritBaniApp) {
    private val data get() = app.data
    private val settings get() = app.settings
    private fun text(key: String, vararg args: Any) = app.strings.text(key, *args)

    /** Every recording a bani can play: the catalog's, then the family voices'. A shabad's aren't among them. */
    val tracks: List<AudioTrack> get() = data.audio.tracks + app.family.tracks

    fun timing(track: Int): List<TimingEntry> = if (FamilyVoices.isFamily(track)) app.family.timing(track) else data.timing(track)

    /** The recording for a bani at the chosen length, in the chosen voice when it has one. */
    fun forBani(id: Int): PlaybackLogic.Pick? = PlaybackLogic.track(id, settings.traditionLength.key, settings.voice(id), tracks)

    fun playlist(set: BaniSet): List<Playback.Item> {
        val voices = set.banis.mapNotNull { b -> settings.voice(b)?.let { b to it } }.toMap()
        return PlaybackLogic.playlist(set.banis, settings.traditionLength.key, voices, tracks)
            .map { Playback.Item(it, it.bani, name(it.bani), timing(it.track)) }
    }

    // Whole books

    /** The voices for a book, the default one first. */
    fun bookVoices(source: String): List<BookAudioSummary> = data.audio.books.filter { it.source == source }
        .sortedWith(compareBy({ if (it.voiceId == PlaybackLogic.DEFAULT_BOOK_VOICE_ID) 0 else 1 }, { it.voiceId }))

    /** A book in the chosen voice, or in the first voice that can be read. */
    fun book(source: String): BookAudio? {
        val voices = bookVoices(source)
        val chosen = settings.preferredVoices[PlaybackLogic.bookKey(source)]
        return (voices.filter { it.voiceId == chosen } + voices).firstNotNullOfOrNull { data.book(it.key) }
    }

    fun bookName(source: String): String = text(if (source == "G") "Sri Guru Granth Sahib Ji" else "Dasam Granth")

    fun bookPlaylist(book: BookAudio): List<Playback.Item> {
        val name = bookName(book.source)
        return book.recordings.map { Playback.Item(AudioTrack(book, it), 0, name, emptyList()) }
    }

    /** The page a saved book place is on: its line's page, else the first page of its recording. */
    fun pageOf(place: Place, source: String): Int? = place.lineId?.let { data.index.locate(it) }?.page
        ?: bookVoices(source).firstNotNullOfOrNull { v -> data.book(v.key)?.recordings?.firstOrNull { it.track == place.track } }?.pages?.firstOrNull()

    // Names, in the app's language

    /** "Ang 123" or "Dasam Granth, page 45" for a book line. */
    fun pageTitle(line: Int): String? = data.index.locate(line)?.let(::pageTitle)
    fun pageTitle(place: LinePlace): String =
        if (place.source == "G") text("Ang %@", place.page) else text("Dasam Granth, page %@", place.page)

    fun name(bani: Int): String = data.baniSummary(bani)?.let(::name) ?: text("Bani")

    fun name(bani: BaniSummary): String = when {
        app.strings.isPunjabi && !bani.g.isNullOrEmpty() -> ReaderLogic.displayGurmukhi(bani.g)
        app.strings.isHindi && !bani.h.isNullOrEmpty() -> bani.h
        else -> bani.englishName
    }

    fun name(raag: Raag): String = if (app.strings.isPunjabi && !raag.g.isNullOrEmpty()) ReaderLogic.displayGurmukhi(raag.g) else raag.e?.let { text(it) } ?: ""

    /** What a recording made here is of: the bani's name, or the shabad's line it was recorded from. It may read a page. */
    fun title(r: FamilyVoices.Recording): String {
        val shabad = r.shabad ?: return name(r.bani)
        return data.line(shabad.line)?.let { ReaderLogic.keepingDandasAttached(shortText(it)) } ?: text("Shabad")
    }

    /** Where it is, for a list: "Ang 201". Null for a bani's. */
    fun place(r: FamilyVoices.Recording): String? = r.shabad?.let { pageTitle(it.line) }

    /** The letters a list row shows under the Gurmukhi: Roman in English, Hindi letters in Hindi, none in Punjabi. */
    fun lettersUnder(line: Line): String? = (if (app.strings.isPunjabi) "" else if (app.strings.isHindi) line.h else line.r).ifEmpty { null }

    /** A line named in one short row, in letters the reader reads. */
    fun shortText(line: Line): String = lettersUnder(line) ?: ReaderLogic.displayGurmukhi(line.g)

    /** A bani's rows at a length (all of them for null), and whether its text varies by length. */
    fun readerItems(bani: Int, length: TraditionLength?): ReaderItems? {
        val lines = data.bani(bani)?.lines ?: return null
        return ReaderItems(ReaderLogic.items(lines, length?.ordinal, data::line), ReaderLogic.lengthVaries(lines))
    }

    data class ReaderItems(val items: List<ReaderItem>, val lengthVaries: Boolean)
}
