@file:OptIn(ExperimentalTextApi::class)

package app.oneglove.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// Good Vibrations: cream glove on black, red-gold-green rings. Same RGB values as ios/OneGlove/Theme/Theme.swift.
val Black = Color(0.067f, 0.067f, 0.067f)
val Card = Color(0.11f, 0.11f, 0.10f)
val Cream = Color(0.965f, 0.933f, 0.863f)
val CreamDim = Cream.copy(alpha = 0.62f)
val Gold = Color(0.961f, 0.757f, 0.196f)
val Red = Color(0.886f, 0.227f, 0.180f)
val Green = Color(0.176f, 0.659f, 0.310f)
val Blue = Color(0.184f, 0.435f, 0.839f)   // APB pins

val OneGloveColors = darkColorScheme(
    primary = Gold, onPrimary = Black, secondary = Gold, onSecondary = Black,
    background = Black, onBackground = Cream, surface = Black, onSurface = Cream,
    surfaceVariant = Card, onSurfaceVariant = CreamDim, surfaceContainer = Card, surfaceContainerHigh = Card,
    error = Red,
)

private val Bebas = FontFamily(Font(R.font.bebas_neue))
// Work Sans ships as one variable font; each weight is the same file with a different wght axis value.
private val WorkSans = FontFamily(listOf(FontWeight.Normal, FontWeight.Medium, FontWeight.SemiBold, FontWeight.Bold).map {
    Font(R.font.work_sans, it, variationSettings = FontVariation.Settings(FontVariation.weight(it.weight)))
})

/** Bebas Neue display text. */
fun display(size: Int, tracking: Double = 0.0) = TextStyle(fontFamily = Bebas, fontSize = size.sp, letterSpacing = tracking.sp)
/** Work Sans body text. */
fun body(size: Int = 16, weight: FontWeight = FontWeight.Normal, tracking: Double = 0.0) =
    TextStyle(fontFamily = WorkSans, fontSize = size.sp, fontWeight = weight, letterSpacing = tracking.sp)

/** The glove silhouette: four fingers and a palm, as in iOS GloveShape. */
fun glovePath(r: Rect) = Path().apply {
    val w = r.width; val h = r.height
    val fingerW = w / 4.6f; val gap = w * 0.04f
    listOf(0.26f, 0.08f, 0f, 0.12f).forEachIndexed { i, t ->
        val x = r.left + i * (fingerW + gap) + w * 0.03f
        addRoundRect(RoundRect(x, r.top + h * t, x + fingerW, r.top + h * 0.7f, CornerRadius(fingerW / 2)))
    }
    addRoundRect(RoundRect(r.left, r.top + h * 0.42f, r.right, r.bottom, CornerRadius(w * 0.3f)))
}

/** The three-ring glove mark, drawn in code so it scales anywhere. */
@Composable
fun GloveMark(size: Dp) {
    Canvas(Modifier.size(size)) {
        val s = this.size.width
        listOf(Red to 0f, Gold to 0.115f, Green to 0.23f).forEach { (color, inset) ->
            val radius = s * (0.46f - inset)
            drawArc(color, 180f, 180f, false, Offset(s / 2 - radius, s * 0.6f - radius), Size(radius * 2, radius * 2),
                style = Stroke(s * 0.07f, cap = StrokeCap.Round))
        }
        val gw = s * 0.5f; val gh = s * 0.62f
        drawPath(glovePath(Rect(Offset((s - gw) / 2, (s - gh) / 2 + s * 0.14f), Size(gw, gh))), Cream)
    }
}

@Composable
fun PrimaryButton(text: String, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        Modifier.fillMaxWidth().alpha(if (enabled) 1f else 0.4f).clip(RoundedCornerShape(14.dp)).background(Gold)
            .clickable(enabled = enabled, onClick = onClick).padding(vertical = 14.dp),
        contentAlignment = Alignment.Center,
    ) { Text(text.uppercase(), color = Black, style = display(24, 1.5)) }
}

@Composable
fun Chip(text: String, color: Color = Gold, modifier: Modifier = Modifier) {
    Text(text.uppercase(), modifier.border(1.dp, color).padding(horizontal = 8.dp, vertical = 4.dp), color = color, style = body(11, FontWeight.SemiBold, 1.2))
}
