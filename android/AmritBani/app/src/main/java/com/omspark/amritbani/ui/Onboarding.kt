package com.omspark.amritbani.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.BiasAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.theme.LocalAppTheme
import kotlinx.coroutines.launch

private const val PAGES = 3

/** The three screens a new listener sees first. [onDone] is Get started or Skip. */
@Composable
fun Onboarding(onDone: () -> Unit) {
    val theme = LocalAppTheme.current
    val pager = rememberPagerState { PAGES }
    val scope = rememberCoroutineScope()
    val last = pager.currentPage == PAGES - 1
    BackHandler(pager.currentPage > 0) { scope.launch { pager.animateScrollToPage(pager.currentPage - 1) } }

    Surface(Modifier.fillMaxSize(), color = theme.backgroundColor) {
        Column(Modifier.windowInsetsPadding(WindowInsets.safeDrawing), horizontalAlignment = Alignment.CenterHorizontally) {
            HorizontalPager(pager, Modifier.weight(1f)) { page ->
                when (page) {
                    0 -> Page(Icons.Filled.WaterDrop, "AmritBani", tr("Read Gurbani while the paath plays. The line being recited is highlighted. Sri Guru Granth Sahib Ji and the Dasam Granth are both on your %@. Reading works without internet. It's free. There are no ads and no sign‑in.", deviceName()))
                    1 -> Page(Icons.Filled.PlayCircle, tr("Nitnem"), tr("Tap Morning and then Play all. It plays from Japji Sahib through Anand Sahib. You can lock your %@ while it plays. Next time it starts where you stopped.", deviceName()))
                    else -> Page(Icons.Filled.Settings, tr("Settings"), tr("The gear at the top right of a bani holds your choices. Pick a reciter and a translation in English, Hindi or Punjabi. Set your tradition's length for Rehras Sahib and other banis. Text size and themes are in Settings on the home screen."))
                }
            }
            Row(Modifier.padding(vertical = 16.dp), Arrangement.spacedBy(8.dp)) {
                for (i in 0 until PAGES) {
                    Box(Modifier.size(8.dp).background(if (i == pager.currentPage) theme.accentColor else theme.secondaryTextColor.copy(alpha = 0.35f), CircleShape))
                }
            }
            Button(
                { if (last) onDone() else scope.launch { pager.animateScrollToPage(pager.currentPage + 1) } },
                Modifier.widthIn(max = 560.dp).fillMaxWidth().padding(horizontal = 24.dp).heightIn(min = 54.dp), shape = RoundedCornerShape(14.dp),
            ) { Text(tr(if (last) "Get started" else "Next"), style = Type.headline) }
            // On the last page it's there but hidden, so the button above stays put at every text size.
            TextButton(onDone, Modifier.padding(vertical = 8.dp).then(if (last) Modifier.alpha(0f).semantics { hideFromAccessibility() } else Modifier), enabled = !last) {
                Text(tr("Skip"), color = theme.secondaryTextColor, style = Type.subheadline)
            }
        }
    }
}

/** One screen: about a third of the way down, and scrolling when large text doesn't fit. */
@Composable
private fun Page(icon: ImageVector, title: String, text: String) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 40.dp, vertical = 24.dp),
        Arrangement.spacedBy(20.dp, BiasAlignment.Vertical(-0.33f)), Alignment.CenterHorizontally) {
        Icon(icon, null, Modifier.size(64.dp), tint = theme.accentColor)
        Text(title, Modifier.semantics { heading() }, color = theme.primaryTextColor, fontSize = 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(text, Modifier.widthIn(max = 560.dp), color = theme.primaryTextColor, fontSize = 20.sp, lineHeight = 30.sp, textAlign = TextAlign.Center)
    }
}
