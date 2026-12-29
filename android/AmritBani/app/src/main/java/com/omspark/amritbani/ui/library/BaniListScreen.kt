package com.omspark.amritbani.ui.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.BaniName
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.SectionHeader
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.tr

/** Every bani, in the library file's groups, as iOS's BaniListView. */
@Composable
fun BaniListScreen() {
    val library = LocalLibrary.current
    AppScreen(tr("Banis")) { padding ->
        CardList(padding) {
            for (group in library.baniGroups) baniGroup(group.banis) { tr(group.name) }
        }
    }
}

/** A heading, then a card of banis that open on their own. Drawn a row at a time, since some groups are long. */
internal fun LazyListScope.baniGroup(banis: List<Int>, heading: @Composable () -> String) {
    item { Box(Modifier.padding(top = 14.dp)) { SectionHeader(heading()) } }
    cardItems(banis) { id ->
        val navigator = LocalNavigator.current
        CardRow({ navigator.open(Route.Bani(id)) }) { BaniName(LocalApp.current.data.baniSummary(id), Modifier.weight(1f)) }
    }
}
