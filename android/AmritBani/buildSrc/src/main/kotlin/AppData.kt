import com.omspark.amritbani.logic.shared.SearchKeys
import groovy.json.JsonGenerator
import groovy.json.JsonSlurper
import java.io.DataOutputStream
import java.io.File
import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.RegularFileProperty
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.InputFile
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction

/**
 * Puts the repo's data/app into the app's assets under Data/ (docs/android-spec.md 3.2 to 3.5). Most files are copied
 * as they are. The three big lists become plain bytes, so a small phone reads them without holding them as text:
 * - index.bin: every line's ID, page and book.
 * - search-*.bin: one file per way of searching, the keys already prepared (SearchKeys), read in place.
 * - kirtan.bin: Find by listening's sound keys.
 */
abstract class AppDataTask : DefaultTask() {
    @get:InputDirectory @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val source: DirectoryProperty

    @get:OutputDirectory
    abstract val output: DirectoryProperty

    @TaskAction
    fun build() {
        val src = source.get().asFile
        if (!File(src, "version.json").exists()) {
            throw GradleException("data/app is missing. Run scripts/fetch_banidb.py and scripts/build_app_data.py first.")
        }
        val out = File(output.get().asFile, "Data").apply { deleteRecursively(); mkdirs() }
        val rewritten = setOf("index.json", "search.json", "kirtan.json")
        src.walkTopDown().filter { it.isFile && it.extension == "json" && it.name !in rewritten }
            .forEach { it.copyTo(File(out, it.relativeTo(src).path)) }
        fun count(dir: String, expected: Int) {
            val n = File(out, dir).listFiles().orEmpty().size
            if (n != expected) throw GradleException("$dir has $n files, expected $expected")
        }
        count("pages/G", 1430)
        count("pages/D", 1428)
        count("banis", 104)
        count("timings", 1787)

        val json = JsonSlurper()
        val index = json.parse(File(src, "index.json")) as Map<*, *>
        val ids = ints(index["ids"])
        val pages = ints(index["page"])
        val sources = strings(index["src"])
        write(File(out, "index.bin")) {
            writeInt(ids.size)
            ids.forEach(::writeInt)
            pages.forEach { writeShort(it) }
            sources.forEach { writeByte(it.single().code) }
        }

        val search = json.parse(File(src, "search.json")) as Map<*, *>
        if (!ints(search["ids"]).contentEquals(ids)) throw GradleException("search.json and index.json list different lines")
        val fl = strings(search["fl"])
        val roman = strings(search["r"])
        lines(File(out, "search-gurmukhi.bin"), fl.map(SearchKeys::gurmukhi))
        lines(File(out, "search-initials.bin"), roman.map(SearchKeys::initials))
        lines(File(out, "search-roman.bin"), roman.map(SearchKeys::roman))
        lines(File(out, "search-skeleton.bin"), roman.map(SearchKeys::skeleton))
        // A line with no Gurmukhi (there are two) isn't found: its page shows nothing for it.
        lines(File(out, "search-english.bin"), strings(search["en"]).mapIndexed { i, s -> if (fl[i].isEmpty()) "" else SearchKeys.english(s) })

        val kirtan = json.parse(File(src, "kirtan.json")) as Map<*, *>
        write(File(out, "kirtan.bin")) {
            val k = ints(kirtan["ids"])
            writeInt(k.size)
            k.forEach(::writeInt)
            ints(kirtan["s"]).forEach(::writeInt)
            writeLines(strings(kirtan["w"]))
        }
        val size = out.walkTopDown().filter { it.isFile }.sumOf { it.length() }
        logger.lifecycle("App data: ${out.walkTopDown().count { it.isFile }} files, ${size / 1_000_000} MB")
    }

    private fun ints(value: Any?): IntArray = (value as List<*>).let { l -> IntArray(l.size) { (l[it] as Number).toInt() } }
    private fun strings(value: Any?): List<String> = (value as List<*>).map { it as String }

    private fun write(file: File, body: DataOutputStream.() -> Unit) =
        DataOutputStream(file.outputStream().buffered(1 shl 16)).use(body)

    private fun lines(file: File, lines: List<String>) = write(file) { writeInt(lines.size); writeLines(lines) }

    /** Where each line starts, one more for the end, then every line's UTF-8 bytes. */
    private fun DataOutputStream.writeLines(lines: List<String>) {
        val bytes = lines.map { it.toByteArray() }
        var at = 0
        bytes.forEach { writeInt(at); at += it.size }
        writeInt(at)
        bytes.forEach(::write)
    }
}

/**
 * The iPhone's String Catalog as one JSON per language in the assets, Strings/en.json and so on, by the English text
 * (docs/android-spec.md 3.5). A text with a plural is an object of its forms. Texts only Android has come from
 * strings-android.json, in the same shape.
 */
abstract class StringsTask : DefaultTask() {
    @get:InputFile @get:PathSensitive(PathSensitivity.NONE)
    abstract val catalog: RegularFileProperty

    @get:InputFile @get:PathSensitive(PathSensitivity.NONE)
    abstract val androidOnly: RegularFileProperty

    @get:OutputDirectory
    abstract val output: DirectoryProperty

    @TaskAction
    fun build() {
        val json = JsonGenerator.Options().disableUnicodeEscaping().build()
        val out = File(output.get().asFile, "Strings").apply { deleteRecursively(); mkdirs() }
        for (language in listOf("en", "pa", "hi")) {
            val texts = sortedMapOf<String, Any>()
            for (file in listOf(catalog, androidOnly)) {
                val strings = (JsonSlurper().parse(file.get().asFile) as Map<*, *>)["strings"] as Map<*, *>
                for ((key, entry) in strings) {
                    val localizations = (entry as Map<*, *>)["localizations"] as? Map<*, *>
                    val value = localizations?.get(language)?.let(::text)
                    if (value != null) texts[key as String] = value
                    else if (language == "en") texts[key as String] = key
                }
            }
            File(out, "$language.json").writeText(json.toJson(texts))
        }
    }

    private fun text(localization: Any?): Any? {
        val l = localization as Map<*, *>
        (l["stringUnit"] as? Map<*, *>)?.let { return it["value"] }
        val variations = l["variations"] as Map<*, *>
        (variations["device"] as? Map<*, *>)?.let { return text(it["other"]) }
        return (variations["plural"] as Map<*, *>).mapValues { text(it.value) }
    }
}
