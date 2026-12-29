package com.omspark.amritbani.ui.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.SwipeToDismissBox
import androidx.compose.material3.SwipeToDismissBoxState
import androidx.compose.material3.SwipeToDismissBoxValue
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.data.DataService
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.LineRow
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.tr

/** Favorite lines, the newest first. A line opens in its page. Swipe one away to remove it. */
@Composable
fun FavoritesScreen() {
    val app = LocalApp.current
    // Only lines still in the data. The ones only a bani has aren't in the index.
    val lines = app.settings.favoriteLines.filter { it >= DataService.BANI_ONLY_BASE || app.data.index.locate(it) != null }
    AppScreen(tr("Favorites"), heart = false) { padding ->
        if (lines.isEmpty()) NoFavorites(padding)
        else CardList(padding) { cardItems(lines, key = { it }) { FavoriteRow(it) } }
    }
}

@Composable
private fun NoFavorites(padding: PaddingValues) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(40.dp),
        Arrangement.spacedBy(14.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
        Icon(Icons.Outlined.FavoriteBorder, null, Modifier.size(44.dp), tint = theme.secondaryTextColor)
        Text(tr("No favorites yet"), color = theme.primaryTextColor, style = Type.headline, textAlign = TextAlign.Center)
        Text(tr("Touch and hold any line. Then tap Add to Favorites."), color = theme.secondaryTextColor, style = Type.subheadline, textAlign = TextAlign.Center)
    }
}

@Composable
private fun FavoriteRow(line: Int) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val removeLabel = tr("Remove from Favorites")
    fun remove() { app.settings.favoriteLines -= line }
    // A line only in a bani (a heading BaniDB keeps outside the books) is shown but doesn't open.
    val open = app.data.index.locate(line)?.let { place -> { navigator.open(Route.Page(place.source, place.page, line)) } }

    // Removed past half the row or with a quick flick, not by a small slip. Not saved: a line added again starts in its place.
    val swipe = remember { SwipeToDismissBoxState(SwipeToDismissBoxValue.Settled) { width -> width / 2 } }
    SwipeToDismissBox(
        swipe, enableDismissFromStartToEnd = false, onDismiss = { remove() },
        backgroundContent = {
            if (swipe.dismissDirection == SwipeToDismissBoxValue.EndToStart) {
                Box(Modifier.fillMaxSize().background(theme.slippedColor).padding(horizontal = 20.dp), Alignment.CenterEnd) {
                    Icon(Icons.Outlined.Delete, null, tint = theme.backgroundColor)
                }
            }
        },
    ) {
        CardRow(open, Modifier.background(theme.cardBackgroundColor).semantics(mergeDescendants = true) {
            customActions = listOf(CustomAccessibilityAction(removeLabel) { remove(); true })
        }) { LineRow(line, Modifier.weight(1f)) }
    }
}
