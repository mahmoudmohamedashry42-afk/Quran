package com.quran.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

val LightBackground = Color(0xFFFAF7F2)
val LightSurface = Color(0xFFFFFFFF)
val PrimaryEmerald = Color(0xFF1B5E20)
val SecondaryGold = Color(0xFFC5A059)
val TextDark = Color(0xFF1E2421)
val TextMuted = Color(0xFF6B7B8C)
val BorderLight = Color(0xFFE0E0E0)

val DarkBackground = Color(0xFF121614)
val DarkSurface = Color(0xFF1A222A)
val SoftEmerald = Color(0xFF2E7D32)
val WarmGold = Color(0xFFE8DFD1)
val TextLight = Color(0xFFF5F0E8)
val BorderDark = Color(0xFF37474F)

val LightQuranColors = lightColorScheme(
    primary = PrimaryEmerald,
    secondary = SecondaryGold,
    background = LightBackground,
    surface = LightSurface,
    onPrimary = Color.White,
    onSecondary = Color.White,
    onBackground = TextDark,
    onSurface = TextDark,
    outline = BorderLight
)

val DarkQuranColors = darkColorScheme(
    primary = SoftEmerald,
    secondary = WarmGold,
    background = DarkBackground,
    surface = DarkSurface,
    onPrimary = Color.White,
    onSecondary = TextDark,
    onBackground = TextLight,
    onSurface = TextLight,
    outline = BorderDark
)

@Composable
fun QuranTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colorScheme = if (darkTheme) DarkQuranColors else LightQuranColors

    MaterialTheme(
        colorScheme = colorScheme,
        content = content
    )
}
