package com.omspark.amritbani.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable

@Composable
fun AmritBaniTheme(
    appTheme: AppTheme = AppTheme.Parchment,
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = colorScheme(appTheme),
        content = content
    )
}

fun colorScheme(t: AppTheme): ColorScheme {
    val base = if (t.isDark) darkColorScheme() else lightColorScheme()
    return base.copy(
        primary = t.accentColor,
        onPrimary = t.onAccentColor,
        primaryContainer = t.highlightColor,
        onPrimaryContainer = t.primaryTextColor,
        secondary = t.accentColor,
        onSecondary = t.onAccentColor,
        secondaryContainer = t.cardBackgroundColor,
        onSecondaryContainer = t.primaryTextColor,
        tertiary = t.accentColor,
        onTertiary = t.onAccentColor,
        background = t.backgroundColor,
        onBackground = t.primaryTextColor,
        surface = t.backgroundColor,
        onSurface = t.primaryTextColor,
        surfaceVariant = t.cardBackgroundColor,
        onSurfaceVariant = t.secondaryTextColor,
        surfaceContainerLowest = t.backgroundColor,
        surfaceContainerLow = t.cardBackgroundColor,
        surfaceContainer = t.cardBackgroundColor,
        surfaceContainerHigh = t.cardBackgroundColor,
        surfaceContainerHighest = t.cardBackgroundColor,
        inverseSurface = t.primaryTextColor,
        inverseOnSurface = t.backgroundColor,
        outline = t.secondaryTextColor,
        outlineVariant = t.secondaryTextColor.copy(alpha = 0.3f),
        error = t.slippedColor,
        onError = t.backgroundColor,
    )
}
