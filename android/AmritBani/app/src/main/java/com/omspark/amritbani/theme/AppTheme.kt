package com.omspark.amritbani.theme

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance

/**
 * The four themes, with exactly the values of iOS's Theme/AppTheme.swift. scripts/check_theme_contrast.py reads both
 * and fails if they differ.
 */
data class AppTheme(
    val name: String,
    val backgroundColor: Color,
    val primaryTextColor: Color,
    val secondaryTextColor: Color,
    val accentColor: Color,
    val cardBackgroundColor: Color,
    /** Behind the line being recited. */
    val highlightColor: Color,
    /** The bar in the margin of the line being recited, so the highlight never relies on color alone. */
    val highlightBarColor: Color,
    /** Learn's Slipped mark and its word. */
    val slippedColor: Color,
) {
    val isDark: Boolean get() = name == "dusk"

    /** Text on the accent: black or white, whichever has more contrast with it. */
    val onAccentColor: Color get() = if (accentColor.luminance() > 0.179f) Color.Black else Color.White

    companion object {
        val Sattva = AppTheme(
            name = "sattva",
            backgroundColor = Color(1.0f, 1.0f, 1.0f),
            primaryTextColor = Color(0.102f, 0.102f, 0.102f),
            secondaryTextColor = Color(0.4f, 0.4f, 0.4f),
            accentColor = Color(0.0f, 0.484f, 0.484f),
            cardBackgroundColor = Color(0.96f, 0.96f, 0.96f),
            highlightColor = Color(0.851f, 0.941f, 0.937f),
            highlightBarColor = Color(0.0f, 0.502f, 0.502f),
            slippedColor = Color(0.7f, 0.29f, 0.0f),
        )

        val Parchment = AppTheme(
            name = "parchment",
            backgroundColor = Color(0.961f, 0.941f, 0.91f),
            primaryTextColor = Color(0.243f, 0.173f, 0.11f),
            secondaryTextColor = Color(0.468f, 0.388f, 0.316f),
            accentColor = Color(0.572f, 0.356f, 0.068f),
            cardBackgroundColor = Color(0.929f, 0.906f, 0.867f),
            highlightColor = Color(0.965f, 0.875f, 0.718f),
            highlightBarColor = Color(0.62f, 0.37f, 0.05f),
            slippedColor = Color(0.73f, 0.07f, 0.17f),
        )

        val Dusk = AppTheme(
            name = "dusk",
            backgroundColor = Color(0.11f, 0.11f, 0.18f),
            primaryTextColor = Color(0.91f, 0.894f, 0.863f),
            secondaryTextColor = Color(0.659f, 0.596f, 0.502f),
            accentColor = Color(0.831f, 0.659f, 0.263f),
            cardBackgroundColor = Color(0.157f, 0.157f, 0.231f),
            highlightColor = Color(0.227f, 0.2f, 0.314f),
            highlightBarColor = Color(0.831f, 0.659f, 0.263f),
            slippedColor = Color(1.0f, 0.56f, 0.5f),
        )

        val Lotus = AppTheme(
            name = "lotus",
            backgroundColor = Color(1.0f, 0.961f, 0.902f),
            primaryTextColor = Color(0.29f, 0.11f, 0.11f),
            secondaryTextColor = Color(0.47f, 0.37f, 0.27f),
            accentColor = Color(0.722f, 0.277f, 0.0f),
            cardBackgroundColor = Color(0.976f, 0.929f, 0.863f),
            highlightColor = Color(0.988f, 0.851f, 0.69f),
            highlightBarColor = Color(0.74f, 0.27f, 0.0f),
            slippedColor = Color(0.7f, 0.03f, 0.24f),
        )

        val all = listOf(Sattva, Parchment, Dusk, Lotus)

        fun named(name: String?): AppTheme = all.firstOrNull { it.name == name } ?: Parchment
    }
}

val LocalAppTheme = staticCompositionLocalOf { AppTheme.Parchment }
