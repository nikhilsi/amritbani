package com.omspark.amritbani.ui.reader

import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.dp

/** Back and forward 15 seconds: a turning arrow around the number. Material's icons have only 5, 10 and 30. */
val Back15: ImageVector by lazy { skip15("Back15", mirrored = false) }
val Forward15: ImageVector by lazy { skip15("Forward15", mirrored = true) }

private fun skip15(name: String, mirrored: Boolean): ImageVector {
    fun x(v: Float) = if (mirrored) 24f - v else v
    val ink = SolidColor(Color.Black)
    return ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).apply {
        path(stroke = ink, strokeLineWidth = 1.8f, strokeLineCap = StrokeCap.Round) {      // the arc, open at the top left
            moveTo(x(12f), 4.6f)
            arcTo(8.2f, 8.2f, 0f, true, !mirrored, x(4.4f), 9.7f)
        }
        path(fill = ink) {                                                                 // the arrowhead
            moveTo(x(12.6f), 1.2f); lineTo(x(12.6f), 8f); lineTo(x(8.2f), 4.6f); close()
        }
        path(stroke = ink, strokeLineWidth = 1.5f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {   // 15
            moveTo(8.2f, 10.8f); lineTo(9.6f, 9.8f); lineTo(9.6f, 15.8f)
            moveTo(15.6f, 9.8f); lineTo(12.6f, 9.8f); lineTo(12.4f, 12.4f)
            curveTo(15.2f, 11.4f, 16.4f, 13f, 15.6f, 14.6f)
            curveTo(14.9f, 16.1f, 13f, 16.1f, 12.2f, 15.2f)
        }
    }.build()
}
