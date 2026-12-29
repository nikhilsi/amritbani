package com.omspark.amritbani.ui.reader

import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.animateScrollBy
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.lazy.LazyListState

/**
 * Brings a row to the middle of the page, gliding or at once. A row taller than the page starts at its top. With
 * Android's animations off, the glide is a jump.
 */
suspend fun LazyListState.center(index: Int, glide: Boolean = true) {
    fun away(): Float? {
        val info = layoutInfo
        val row = info.visibleItemsInfo.firstOrNull { it.index == index } ?: return null
        val top = info.viewportStartOffset + info.beforeContentPadding
        val bottom = info.viewportEndOffset - info.afterContentPadding
        return if (row.size > bottom - top) (row.offset - top).toFloat() else row.offset + row.size / 2f - (top + bottom) / 2f
    }
    if (away() == null) scrollToItem(index)
    val distance = away() ?: return
    if (glide) animateScrollBy(distance, tween(350)) else scrollBy(distance)
}
