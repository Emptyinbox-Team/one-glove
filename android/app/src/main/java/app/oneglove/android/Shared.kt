package app.oneglove.android

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage

/** Photo for a sighting: real upload, or drawn placeholder art for the demo seed. */
@Composable
fun SightingPhoto(s: Sighting, modifier: Modifier = Modifier) {
    val url = s.photoUrl
    if (url != null) AsyncImage(url, contentDescription = s.caption, modifier = modifier.background(Card), contentScale = ContentScale.Crop)
    else GloveArt(s, modifier)
}

private val grounds = listOf(Color(0.87f, 0.91f, 0.93f), Color(0.91f, 0.89f, 0.83f), Color(0.81f, 0.85f, 0.76f), Color(0.85f, 0.82f, 0.90f), Color(0.94f, 0.87f, 0.79f))

private fun gloveColour(name: String?) = when (name) {
    "black" -> Color(0.11f, 0.11f, 0.11f); "red" -> Color(0.85f, 0.22f, 0.17f); "orange" -> Color(0.95f, 0.55f, 0.16f)
    "brown" -> Color(0.48f, 0.29f, 0.16f); "tan" -> Color(0.79f, 0.64f, 0.45f); "grey" -> Color(0.54f, 0.54f, 0.54f)
    "white" -> Color(0.95f, 0.95f, 0.95f); "navy" -> Color(0.12f, 0.18f, 0.36f); "blue" -> Color(0.18f, 0.44f, 0.84f)
    "green" -> Color(0.18f, 0.62f, 0.31f); "pink" -> Color(0.94f, 0.50f, 0.69f); "yellow" -> Color(0.95f, 0.79f, 0.30f)
    "purple" -> Color(0.48f, 0.30f, 0.68f); else -> Color(0.4f, 0.4f, 0.4f)
}

/** Flat placeholder glove in the sighting's colour, same idea as the web OG_ART and the iOS GloveArt. */
@Composable
fun GloveArt(s: Sighting, modifier: Modifier = Modifier) {
    val i = s.demoIndex ?: 0
    Canvas(modifier.clipToBounds()) {
        val w = size.width
        drawRect(grounds[i % grounds.size])
        drawOval(Color.Black.copy(alpha = 0.07f), Offset(center.x - w * 0.425f, center.y + w * 0.18f - w * 0.16f), Size(w * 0.85f, w * 0.32f))
        rotate((i * 37 % 70 - 35).toFloat()) {
            drawPath(glovePath(Rect(Offset(center.x - w * 0.21f, center.y - w * 0.26f), Size(w * 0.42f, w * 0.52f))), gloveColour(s.colours.firstOrNull()))
        }
    }
}

@Composable
fun SightingCard(s: Sighting, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(modifier.clip(RoundedCornerShape(14.dp)).background(Card).clickable(onClick = onClick)) {
        Box {
            SightingPhoto(s, Modifier.fillMaxWidth().height(150.dp))
            if (s.apb) Text("APB", Modifier.padding(8.dp).clip(RoundedCornerShape(6.dp)).background(Blue).padding(horizontal = 7.dp, vertical = 4.dp), color = Color.White, style = body(10, FontWeight.Bold, 1.5))
            else if (s.status != "live") Chip(s.status, if (s.status == "reunited") Green else Gold, Modifier.padding(8.dp).background(Black.copy(alpha = 0.7f)))
        }
        Column(Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(s.caption, color = Cream, style = body(13, FontWeight.Medium), maxLines = 2, minLines = 2, overflow = TextOverflow.Ellipsis)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(listOfNotNull(s.city, s.country?.let(::flag)).joinToString(" "), Modifier.weight(1f), color = CreamDim, style = body(12), maxLines = 1, overflow = TextOverflow.Ellipsis)
                Icon(Icons.Outlined.FavoriteBorder, null, Modifier.size(13.dp), tint = CreamDim)
                Text("${s.likesCount}", color = CreamDim, style = body(12))
                s.distanceM?.let { Text(km(it), color = Gold, style = body(12, FontWeight.Medium)) }
            }
        }
    }
}

/** Two-column grid for short lists that sit inside a scrolling column. */
@Composable
fun CardGrid(rows: List<Sighting>, onSelect: (Sighting) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        rows.chunked(2).forEach { pair ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                pair.forEach { s -> SightingCard(s, Modifier.weight(1f)) { onSelect(s) } }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}

@Composable
fun SectionHeader(title: String, link: String? = null, action: () -> Unit = {}) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title.uppercase(), Modifier.weight(1f), color = Cream, style = display(28, 1.5))
        if (link != null) Text(link, Modifier.clickable(onClick = action).padding(vertical = 6.dp), color = Gold, style = body(14, FontWeight.SemiBold))
    }
}

@Composable
fun Label(text: String) = Text(text.uppercase(), color = CreamDim, style = body(11, FontWeight.SemiBold, 1.5))

/** Single-choice chips in a sideways-scrolling row; tapping the selected chip clears it. */
@Composable
fun <T> ChipPicker(items: List<T>, label: (T) -> String, selection: T?, onSelect: (T?) -> Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items.forEach { item ->
            val on = selection == item
            Text(label(item), Modifier.clip(CircleShape).background(if (on) Gold else Card).clickable { onSelect(if (on) null else item) }.padding(horizontal = 12.dp, vertical = 7.dp),
                color = if (on) Black else Cream, style = body(13, FontWeight.Medium))
        }
    }
}

@Composable
fun Field(value: String, onChange: (String) -> Unit, placeholder: String, modifier: Modifier = Modifier, lines: Int = 1, url: Boolean = false, onDone: (() -> Unit)? = null) {
    TextField(
        value, onChange, modifier.fillMaxWidth(), textStyle = body(15),
        placeholder = { Text(placeholder, color = CreamDim, style = body(15), maxLines = 1, overflow = TextOverflow.Ellipsis) },
        singleLine = lines == 1, minLines = lines,
        keyboardOptions = KeyboardOptions(
            capitalization = if (url) KeyboardCapitalization.None else KeyboardCapitalization.Sentences,
            keyboardType = if (url) KeyboardType.Uri else KeyboardType.Text,
            imeAction = if (onDone != null) ImeAction.Search else ImeAction.Default,
        ),
        keyboardActions = KeyboardActions(onSearch = { onDone?.invoke() }),
        shape = RoundedCornerShape(12.dp),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = Card, unfocusedContainerColor = Card, focusedTextColor = Cream, unfocusedTextColor = Cream,
            cursorColor = Gold, focusedIndicatorColor = Color.Transparent, unfocusedIndicatorColor = Color.Transparent,
        ),
    )
}

/** Full-screen page over the tabs (the Android stand-in for an iOS sheet). Back closes it. */
@Composable
fun Page(closeLabel: String, onClose: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    BackHandler(onBack = onClose)
    Surface(Modifier.fillMaxSize(), color = Black, contentColor = Cream) {
        Column(Modifier.systemBarsPadding().imePadding()) {
            TextButton(onClick = onClose, Modifier.padding(horizontal = 4.dp)) { Text(closeLabel, color = Gold, style = body(16)) }
            content()
        }
    }
}

fun toast(ctx: Context, message: String) = Toast.makeText(ctx, message, Toast.LENGTH_SHORT).show()

fun openUrl(ctx: Context, url: String) { runCatching { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) } }

/** Android share sheet with the same text iOS shares. ponytail: text only, no rendered 1080x1350 poster; add it if shares need the image. */
fun share(ctx: Context, s: Sighting) {
    ctx.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, shareText(s)), null))
}
