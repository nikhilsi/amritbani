package com.omspark.amritbani.ui

import android.util.Log
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalFocusManager
import androidx.lifecycle.Lifecycle
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.toRoute
import com.omspark.amritbani.data.Library
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.library.BaniListScreen
import com.omspark.amritbani.ui.library.CompositionScreen
import com.omspark.amritbani.ui.library.DasamScreen
import com.omspark.amritbani.ui.library.FavoritesScreen
import com.omspark.amritbani.ui.library.HomeScreen
import com.omspark.amritbani.ui.library.HukamnamaScreen
import com.omspark.amritbani.ui.library.Kept
import com.omspark.amritbani.ui.library.RaagListScreen
import com.omspark.amritbani.ui.library.RaagScreen
import com.omspark.amritbani.ui.library.SetScreen
import com.omspark.amritbani.ui.reader.BaniReaderScreen
import com.omspark.amritbani.ui.reader.PageReaderScreen
import com.omspark.amritbani.ui.reader.SetPlayerScreen
import com.omspark.amritbani.ui.recordings.RecordingScreen
import com.omspark.amritbani.ui.settings.AboutScreen
import com.omspark.amritbani.ui.settings.CharacterCheckScreen
import com.omspark.amritbani.ui.settings.DownloadsScreen
import com.omspark.amritbani.ui.settings.HelpScreen
import com.omspark.amritbani.ui.settings.SettingsScreen
import kotlinx.coroutines.launch

/** The library, read before any screen shows. The line index and the recordings are in memory by then too. */
val LocalLibrary = staticCompositionLocalOf<Library> { error("No library") }

/** "phone" or "tablet", for the texts that name the device. */
@Composable
fun deviceName(): String = tr(if (LocalConfiguration.current.smallestScreenWidthDp >= 600) "tablet" else "phone")

/** Every screen of the app and the way between them: iOS's ContentView. */
@Composable
fun AppRoot(startAt: Route? = null) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val controller = rememberNavController()
    val focus = LocalFocusManager.current
    var homeResets by remember { mutableIntStateOf(0) }
    val navigator = remember(controller) {
        object : Navigator {
            /** Only from the screen in front, so a double tap opens one screen, and with the keyboard put away first. */
            private fun settled() = controller.currentBackStackEntry?.lifecycle?.currentState == Lifecycle.State.RESUMED
            override fun open(route: Route) {
                if (!settled()) return
                focus.clearFocus()
                controller.navigate(route)
            }
            override fun back() { if (settled()) controller.popBackStack() }
            override fun home() {
                focus.clearFocus()
                homeResets += 1
                controller.popBackStack<Route.Home>(inclusive = false)
            }
        }
    }

    val library by loaded { app.data.index; app.data.audio; app.data.version; app.data.library }
    Box(Modifier.fillMaxSize().background(theme.backgroundColor), contentAlignment = Alignment.Center) {
        val ready = library ?: return@Box Spinner()
        CompositionLocalProvider(LocalNavigator provides navigator, LocalLibrary provides ready) {
            if (app.settings.hasSeenOnboarding) Screens(controller, homeResets) else Onboarding { app.settings.hasSeenOnboarding = true }
        }
        LaunchedEffect(Unit) { if (startAt != null) controller.navigate(startAt) }
    }

    // The voice or length changed while something is loaded, from any screen.
    LaunchedEffect(app.settings.traditionLength, app.settings.preferredVoices) { if (library != null) app.refreshPlaying() }
    // A recording Android cut off by closing the app is saved, then any whose timing was cut off is timed, now and when the
    // model arrives.
    LaunchedEffect(library != null) {
        if (library == null || !app.hasSpeech) return@LaunchedEffect
        app.scope.launch { runCatching { app.family.saveCutOff() }.onFailure { Log.w("AmritBani", "A cut-off recording waits for the next launch", it) } }.join()
        snapshotFlow { app.model.state == KirtanModelStore.State.Ready }.collect { if (it) app.scope.launch { app.familyTiming.timePending() } }
    }
    // A recording's timing finished: the player takes it, if that recording is loaded.
    LaunchedEffect(app.family.recordings) { app.playback.takeTimings(app.family.recordings.map(app.family::track), app.recordings::timing) }
}

@Composable
private fun Screens(controller: NavHostController, homeResets: Int) {
    val library = LocalLibrary.current
    // Short, since a tap counts only once the screen it's on has settled.
    NavHost(controller, startDestination = Route.Home, enterTransition = { fadeIn(tween(200)) }, exitTransition = { fadeOut(tween(200)) }) {
        composable<Route.Home> { HomeScreen(homeResets) }
        composable<Route.Settings> { SettingsScreen() }
        composable<Route.Help> { HelpScreen() }
        composable<Route.About> { AboutScreen() }
        composable<Route.CharacterCheck> { CharacterCheckScreen() }
        composable<Route.Downloads> { DownloadsScreen() }
        composable<Route.Favorites> { FavoritesScreen(Kept.FAVORITES) }
        composable<Route.MyRecordings> { FavoritesScreen(Kept.RECORDINGS) }
        composable<Route.Recording> { entry -> entry.toRoute<Route.Recording>().let { RecordingScreen(it.track, it.play) } }
        composable<Route.Hukamnama> { HukamnamaScreen() }
        composable<Route.Set> { entry -> library.sets.firstOrNull { it.key == entry.toRoute<Route.Set>().key }?.let { SetScreen(it) } }
        composable<Route.SetPlayer> { entry ->
            val route = entry.toRoute<Route.SetPlayer>()
            library.sets.firstOrNull { it.key == route.key }?.let { SetPlayerScreen(it, route.bani) }
        }
        composable<Route.Bani> { BaniReaderScreen(it.toRoute<Route.Bani>().id) }
        composable<Route.AllBanis> { BaniListScreen() }
        composable<Route.Raags> { RaagListScreen() }
        composable<Route.Raag> { entry -> library.raags.firstOrNull { it.id == entry.toRoute<Route.Raag>().id }?.let { RaagScreen(it) } }
        composable<Route.Page> { entry -> entry.toRoute<Route.Page>().let { PageReaderScreen(it.source, it.number, it.line) } }
        composable<Route.Dasam> { DasamScreen() }
        composable<Route.Composition> { entry ->
            library.dasamCompositions.firstOrNull { it.page == entry.toRoute<Route.Composition>().page }?.let { CompositionScreen(it) }
        }
    }
}
