package com.omspark.amritbani.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.State
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.R
import com.omspark.amritbani.theme.LocalAppTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

val LocalApp = staticCompositionLocalOf<AmritBaniApp> { error("No app") }

/** Opening screens and going home, from anywhere. AppRoot sets it. */
interface Navigator {
    fun open(route: Route)
    fun back()
    fun home()
}

val LocalNavigator = staticCompositionLocalOf<Navigator> { error("No navigator") }

/** A text by its English words, in the app's language (Strings). */
@Composable
fun tr(key: String, vararg args: Any): String = LocalApp.current.strings.text(key, *args)

/** Something read from disk off the main thread, null until it's in. Read again when a key changes. */
@Composable
fun <T> loaded(vararg keys: Any?, read: suspend () -> T?): State<T?> =
    produceState<T?>(null, *keys) { value = withContext(Dispatchers.IO) { read() } }

/** What a read came back with, so nothing found isn't mistaken for not read yet. */
class Found<T>(val it: T?)

/**
 * Sant Lipi, made for Gurbani (Shabad OS, SIL Open Font License 1.1). It draws the rare marks in the text that phones'
 * own fonts miss. It's a variable font whose default weight, 100, is too thin to read, so each weight asks for its own.
 */
@OptIn(androidx.compose.ui.text.ExperimentalTextApi::class)
val SantLipi = FontFamily(
    Font(R.font.sant_lipi, FontWeight.Normal, variationSettings = FontVariation.Settings(FontVariation.weight(400))),
    Font(R.font.sant_lipi, FontWeight.Medium, variationSettings = FontVariation.Settings(FontVariation.weight(500))),
)

/** The text sizes used outside the Gurbani itself, the same as the iPhone's. They follow the phone's text size. */
object Type {
    val title = TextStyle(fontSize = 22.sp, lineHeight = 28.sp, fontWeight = FontWeight.SemiBold)
    val headline = TextStyle(fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold)
    val body = TextStyle(fontSize = 17.sp, lineHeight = 23.sp)
    val subheadline = TextStyle(fontSize = 15.sp, lineHeight = 20.sp)
    val footnote = TextStyle(fontSize = 13.sp, lineHeight = 18.sp)
    val caption = TextStyle(fontSize = 12.sp, lineHeight = 16.sp)
}

/** What the gear opens on a screen. */
sealed interface Gear {
    data object Settings : Gear
    /** This reading screen's options. */
    class Options(val open: () -> Unit) : Gear
    /** No gear: on Settings itself. */
    data object None : Gear
}

/**
 * A screen: the bar with Back, the house, the title, the heart for Favorites (filled once there are some) and the gear,
 * then what's on it. [start] replaces Back and the house on Home.
 *
 * A reader passes [ready] false until its lines and its player are read. The screen is then made anew, measured from the
 * top down. A list that arrived together with the bar under it would be measured before the bar, in too tall a space, and
 * near its end it would lose its place.
 */
@Composable
fun AppScreen(
    title: String,
    gear: Gear = Gear.Settings,
    heart: Boolean = true,
    start: (@Composable () -> Unit)? = null,
    ready: Boolean = true,
    bottomBar: @Composable () -> Unit = {},
    content: @Composable (PaddingValues) -> Unit,
) = key(ready) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val settings = LocalApp.current.settings
    Scaffold(
        containerColor = theme.backgroundColor,
        contentColor = theme.primaryTextColor,
        contentWindowInsets = WindowInsets.safeDrawing,
        topBar = {
            Row(
                Modifier.fillMaxWidth().background(theme.backgroundColor)
                    .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                    .heightIn(min = 56.dp).padding(horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (start != null) start() else {
                    BarButton(Icons.AutoMirrored.Filled.ArrowBack, tr("Back"), navigator::back)
                    BarButton(Icons.Outlined.Home, tr("Home"), navigator::home)
                }
                // Up to two lines, smaller to fit. It stops growing early, so the longest names aren't cut off.
                val density = LocalDensity.current
                CompositionLocalProvider(LocalDensity provides Density(density.density, minOf(density.fontScale, 1.3f))) {
                    Text(
                        title, Modifier.weight(1f).padding(horizontal = 4.dp).semantics { heading() },
                        color = theme.primaryTextColor, textAlign = TextAlign.Center, maxLines = 2,
                        style = Type.headline.copy(lineHeight = TextStyle.Default.lineHeight),
                        autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = 17.sp, stepSize = 0.5.sp),
                    )
                }
                if (heart) BarButton(if (settings.favoriteLines.isEmpty()) Icons.Outlined.FavoriteBorder else Icons.Filled.Favorite,
                    tr("Favorites")) { navigator.open(Route.Favorites) }
                when (gear) {
                    Gear.Settings -> BarButton(Icons.Outlined.Settings, tr("Settings")) { navigator.open(Route.Settings) }
                    is Gear.Options -> BarButton(Icons.Outlined.Settings, tr("Options"), gear.open)
                    Gear.None -> {}
                }
            }
        },
        bottomBar = { if (ready) bottomBar() },
        content = { if (ready) content(it) else Spinner(Modifier.padding(it)) },
    )
}

@Composable
fun BarButton(icon: ImageVector, label: String, onClick: () -> Unit) {
    IconButton(onClick) { Icon(icon, label, tint = LocalAppTheme.current.accentColor) }
}

/** A scrolling list of cards, at most 720 dp wide. */
@Composable
fun CardList(padding: PaddingValues, state: LazyListState = rememberLazyListState(), content: LazyListScope.() -> Unit) {
    Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.TopCenter) {
        LazyColumn(Modifier.widthIn(max = 720.dp).fillMaxSize(), state, contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 24.dp), content = content)
    }
}

/** Rows in one rounded card, with an optional heading over it and a note under it. */
@Composable
fun CardSection(modifier: Modifier = Modifier, header: String? = null, footer: String? = null, content: @Composable ColumnScope.() -> Unit) {
    val theme = LocalAppTheme.current
    Column(modifier.fillMaxWidth().padding(top = 14.dp)) {
        if (header != null) SectionHeader(header)
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(CORNER)).background(theme.cardBackgroundColor), content = content)
        if (footer != null) Text(footer, Modifier.padding(horizontal = 16.dp, vertical = 8.dp), color = theme.secondaryTextColor, style = Type.footnote)
    }
}

@Composable
fun SectionHeader(text: String) {
    Text(text, Modifier.padding(start = 16.dp, end = 16.dp, bottom = 6.dp).semantics { heading() },
        color = LocalAppTheme.current.accentColor, style = Type.footnote, fontWeight = FontWeight.SemiBold)
}

private val CORNER = 12.dp

/** A long list's rows as one card, drawn a row at a time. */
fun <T> LazyListScope.cardItems(list: List<T>, key: ((T) -> Any)? = null, row: @Composable (T) -> Unit) {
    items(list.size, key?.let { k -> { i -> k(list[i]) } }) { i ->
        val shape = when {
            list.size == 1 -> RoundedCornerShape(CORNER)
            i == 0 -> RoundedCornerShape(topStart = CORNER, topEnd = CORNER)
            i == list.size - 1 -> RoundedCornerShape(bottomStart = CORNER, bottomEnd = CORNER)
            else -> RectangleShape
        }
        Column(Modifier.fillMaxWidth().clip(shape).background(LocalAppTheme.current.cardBackgroundColor)) {
            row(list[i])
            if (i < list.size - 1) CardDivider()
        }
    }
}

@Composable
fun CardDivider() = HorizontalDivider(Modifier.padding(start = 16.dp), color = LocalAppTheme.current.secondaryTextColor.copy(alpha = 0.18f))

/**
 * One row of a card, at least 48 dp high. With [onClick] it opens something; [chevron] shows that it opens a screen.
 * [clickLabel]: what a tap does, for the screen reader, where the row's words don't say.
 */
@Composable
fun CardRow(onClick: (() -> Unit)? = null, modifier: Modifier = Modifier, chevron: Boolean = onClick != null, clickLabel: String? = null, content: @Composable RowScope.() -> Unit) {
    val theme = LocalAppTheme.current
    Row(
        modifier.fillMaxWidth().then(if (onClick != null) Modifier.clickable(onClickLabel = clickLabel, role = Role.Button, onClick = onClick) else Modifier)
            .heightIn(min = 48.dp).padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        content()
        if (chevron) Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, Modifier.padding(start = 6.dp), tint = theme.secondaryTextColor.copy(alpha = 0.6f))
    }
}

/** An icon and a label in the accent color, for a card's actions such as Play all. */
@Composable
fun RowScope.ActionLabel(icon: ImageVector, text: String) {
    val theme = LocalAppTheme.current
    Icon(icon, null, tint = theme.accentColor)
    Text(text, Modifier.weight(1f).padding(start = 12.dp), color = theme.accentColor, style = Type.headline)
}

@Composable
fun Spinner(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(color = LocalAppTheme.current.accentColor)
    }
}
