package com.omspark.amritbani.ui.reader

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.FileProvider
import androidx.core.content.res.ResourcesCompat
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.R
import com.omspark.amritbani.data.Library
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.theme.AppTheme
import java.io.File

/**
 * A line to share: a card as a picture, in the reader's theme, and the same words as text. The card has the place, the
 * line in Gurmukhi, its Roman and Hindi letters when they're on, its translation and the app's name.
 */
object ShareCard {
    /** The card is 480 points wide, drawn at 3 pixels a point, as on the iPhone. */
    private const val SCALE = 3f
    private const val WIDTH = 480f
    private const val MARGIN = 32f
    private const val GAP = 18f

    fun share(context: Context, app: AmritBaniApp, line: Line, place: String, library: Library, theme: AppTheme) {
        val settings = app.settings
        val translation = shownTranslation(line, settings, library)
        val translator = translation?.let { t -> library.translatorOptions(t.language).firstOrNull { it.first == t.key }?.second }?.let { app.strings.text(it) }
        val picture = draw(context, line, place, translation?.text, translator, settings.showRoman, settings.showHindi, theme)
        val folder = File(context.cacheDir, "shared").apply { mkdirs() }
        val file = File(folder, "AmritBani.png")
        file.outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val text = ReaderLogic.shareText(line, settings.showRoman, settings.showHindi, translation?.text, translator, place) +
            "\n\n" + app.strings.text("Shared from AmritBani")
        val send = Intent(Intent.ACTION_SEND).setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri).putExtra(Intent.EXTRA_TEXT, text)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri(null, uri)           // the picture's preview in Android's share screen
        context.startActivity(Intent.createChooser(send, null))
    }

    fun draw(context: Context, line: Line, place: String, translation: String?, translator: String?, roman: Boolean, hindi: Boolean, theme: AppTheme): Bitmap {
        val santLipi = ResourcesCompat.getFont(context, R.font.sant_lipi)
        fun paint(size: Float, color: Color, face: Typeface? = null) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = size * SCALE
            this.color = color.toArgb()
            typeface = face
            if (face === santLipi) fontVariationSettings = "'wght' 400"
        }
        val bold = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        fun text(s: String, paint: TextPaint, spacing: Float = 0f): StaticLayout =
            StaticLayout.Builder.obtain(s, 0, s.length, paint, ((WIDTH - 2 * MARGIN) * SCALE).toInt())
                .setAlignment(Layout.Alignment.ALIGN_CENTER).setLineSpacing(spacing * SCALE, 1f).build()

        val under = theme.secondaryTextColor
        val parts = listOfNotNull(
            text(place, paint(13f, theme.accentColor, bold)),
            text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)), paint(24f, theme.primaryTextColor, santLipi), 6f),
            if (roman && line.r.isNotEmpty()) text(line.r, paint(14f, under)) else null,
            if (hindi && line.h.isNotEmpty()) text(line.h, paint(14.5f, under)) else null,
            if (translation != null) null else text("AmritBani", paint(11f, theme.accentColor)),
        )
        val after = if (translation == null) emptyList() else listOfNotNull(
            text(ReaderLogic.displayGurmukhi(translation), paint(15f, theme.primaryTextColor), 4f),
            translator?.let { text(it, paint(11f, under)) },
            text("AmritBani", paint(11f, theme.accentColor)),
        )
        val gaps = (parts.size + after.size - 1 + if (after.isEmpty()) 0 else 1) * GAP
        val height = (2 * MARGIN + gaps) * SCALE + (parts + after).sumOf { it.height }
        val bitmap = Bitmap.createBitmap((WIDTH * SCALE).toInt(), height.toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(theme.backgroundColor.toArgb())
        canvas.translate(MARGIN * SCALE, MARGIN * SCALE)
        fun put(layouts: List<StaticLayout>) = layouts.forEach {
            it.draw(canvas)
            canvas.translate(0f, it.height + GAP * SCALE)
        }
        put(parts)
        if (after.isNotEmpty()) {
            // A short rule between the line and its translation.
            val middle = (WIDTH / 2 - MARGIN) * SCALE
            canvas.drawRect(middle - 30 * SCALE, 0f, middle + 30 * SCALE, SCALE,
                Paint().apply { color = theme.accentColor.copy(alpha = 0.3f).toArgb() })
            canvas.translate(0f, GAP * SCALE)
            put(after)
        }
        return bitmap
    }
}
