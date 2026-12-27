package com.xin.flaremusic

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp
import androidx.compose.runtime.Composable

/**
 * FlareMusic's shared Liquid Glass surface.
 *
 * Uses layered translucent gradients, a soft specular highlight and a fine
 * edge stroke. It deliberately avoids opaque Material cards so artwork and
 * ambient colour can show through the interface.
 */
fun Modifier.liquidGlass(
    shape: Shape = RoundedCornerShape(24.dp),
    tint: Color = Color.White,
    strength: Float = 1f
): Modifier = this
    .clip(shape)
    // Layered highlights create a soft, luminous glass surface without an opaque card fill.
    .background(
        Brush.linearGradient(
            colors = listOf(
                Color.White.copy(alpha = 0.16f * strength),
                tint.copy(alpha = 0.075f * strength),
                Color.Transparent,
                tint.copy(alpha = 0.095f * strength)
            )
        )
    )
    .background(
        Brush.radialGradient(
            colors = listOf(
                Color.White.copy(alpha = 0.12f * strength),
                tint.copy(alpha = 0.035f * strength),
                Color.Transparent
            )
        )
    )
    .border(
        width = 1.dp,
        brush = Brush.linearGradient(
            colors = listOf(
                Color.White.copy(alpha = 0.42f * strength),
                Color.White.copy(alpha = 0.10f * strength),
                tint.copy(alpha = 0.22f * strength),
                Color.White.copy(alpha = 0.18f * strength)
            )
        ),
        shape = shape
    )

/** Subtle top-edge reflection used inside larger glass panels. */
@Composable
fun LiquidGlassHighlight(modifier: Modifier = Modifier) {
    Box(
        modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    0f to Color.White.copy(alpha = 0.105f),
                    0.22f to Color.White.copy(alpha = 0.025f),
                    0.58f to Color.Transparent,
                    1f to Color.Transparent
                )
            )
    )
}
