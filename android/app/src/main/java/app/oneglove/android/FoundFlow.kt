package app.oneglove.android

import android.graphics.Bitmap
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.outlined.CameraAlt
import androidx.compose.material.icons.outlined.Photo
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.time.Instant
import java.util.UUID

private val lastSeenOptions = listOf(0 to "Today", 24 to "Yesterday", 96 to "A few days ago", 240 to "Last week")

/** See glove, photo, caption, post. No account. kind "lost" is the APB variant of the same form. */
@Composable
fun FoundFlow(kind: String, onClose: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val apb = kind == "lost"
    val ideas = if (apb) apbIdeas else captionIdeas

    var photo by remember { mutableStateOf<Bitmap?>(null) }
    var caption by remember { mutableStateOf(ideas.random()) }
    var hoursAgo by remember { mutableStateOf<Int?>(0) }
    var reward by remember { mutableStateOf("") }
    var type by remember { mutableStateOf<String?>(null) }
    var colour by remember { mutableStateOf<String?>(null) }
    var place by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var showTerms by remember { mutableStateOf(false) }
    var posted by remember { mutableStateOf<Sighting?>(null) }

    val shotUri = remember { FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", File(ctx.cacheDir, "shot.jpg")) }
    fun pick(uri: android.net.Uri) { scope.launch {
        val bmp = withContext(Dispatchers.IO) { loadPhoto(ctx, uri) }
        if (bmp != null) photo = bmp else toast(ctx, "Couldn't load that photo. Try another, or take one with the camera.")
    } }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> if (ok) pick(shotUri) }
    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri -> if (uri != null) pick(uri) }
    fun shoot() { runCatching { camera.launch(shotUri) }.onFailure { toast(ctx, "No camera app found") } }

    // Like iOS, the flow opens straight into the camera.
    RequestLocation()
    LaunchedEffect(Unit) { runCatching { camera.launch(shotUri) } }

    fun submit() {
        val bmp = photo ?: return
        busy = true; error = null
        scope.launch {
            // No GPS fix yet: fall back to the typed place.
            val fix = Loc.current?.let { Triple(it.latitude to it.longitude, Loc.city, Loc.country) }
                ?: Loc.place(ctx, place.trim())?.let { Triple(it.latitude to it.longitude, it.locality, it.countryCode) }
            if (fix == null) { error = "Couldn't find where that is. Add the town, e.g. \"Coop, Unterägeri\"."; busy = false; return@launch }
            val (ll, city, country) = fix
            try {
                val path = Api.uploadPhoto(withContext(Dispatchers.Default) { bmp.jpeg() })
                val n = NewSighting(
                    id = UUID.randomUUID().toString(), kind = kind, reward = reward.trim().ifEmpty { null }, photoPath = path, caption = caption.trim(),
                    gloveType = type ?: "glove", colours = listOfNotNull(colour), lat = ll.first, lng = ll.second,
                    place = place.trim().ifEmpty { null } ?: Loc.placeName, city = city, country = country,
                    foundAt = Instant.now().minusSeconds((hoursAgo ?: 0) * 3600L).toString(),
                    deviceId = Session.deviceId, ownerId = Session.userId,
                )
                Api.submit(n)
                val s = n.toSighting()
                Wall.insert(s); Session.remember(s.id); posted = s
            } catch (e: Exception) { error = "Couldn't post: ${e.message}" }
            busy = false
        }
    }

    posted?.let { s -> Page("Done", onClose) { PostedView(s, onClose) }; return }

    Page("Cancel", onClose) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Text(if (apb) "ALL POINTS BULLETIN" else "FOUND A GLOVE?", color = if (apb) Blue else Gold, style = display(36, 2.0))
            Text(
                if (apb) "Photograph the glove you still have, tell us where you last had both, and every spotter nearby sees it."
                else "Photograph it where it lies. Leave it there; the owner comes to it.",
                color = CreamDim, style = body(14),
            )

            Box(Modifier.fillMaxWidth().height(300.dp).clip(RoundedCornerShape(16.dp)).background(Card).clickable { shoot() }, contentAlignment = Alignment.Center) {
                val p = photo
                if (p != null) Image(p.asImageBitmap(), "Your photo", Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                else Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.Filled.CameraAlt, null, Modifier.size(40.dp), tint = CreamDim)
                    Text(if (apb) "The surviving glove" else "Tap to shoot", color = CreamDim, style = body(14))
                }
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                IconLink(Icons.Outlined.CameraAlt, "Camera") { shoot() }
                IconLink(Icons.Outlined.Photo, "Library") { gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
            }

            if (apb) {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Label("Last seen")
                    ChipPicker(lastSeenOptions, { it.second }, lastSeenOptions.firstOrNull { it.first == hoursAgo }) { hoursAgo = it?.first }
                }
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Label("Reward (optional)")
                    Field(reward, { reward = it }, "A beer, a hug, eternal gratitude…")
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Label(if (apb) "The bulletin" else "Caption")
                    Text("Shuffle", Modifier.clickable { caption = ideas.filter { it != caption }.random() }.padding(vertical = 4.dp), color = Gold, style = body(13, FontWeight.SemiBold))
                }
                Field(caption, { caption = it.take(220) }, "Give it a voice", lines = 2)   // og_sightings.caption is capped at 220 characters
            }
            ChipPicker(gloveTypes, { it.second }, gloveTypes.firstOrNull { it.first == type }) { type = it?.first }
            ChipPicker(colourOptions, { it.replaceFirstChar(Char::uppercase) }, colour) { colour = it }

            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Label("Where")
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.MyLocation, null, Modifier.size(16.dp), tint = Green)
                    Text(
                        when {
                            Loc.current != null -> Loc.summary ?: "Located"
                            Loc.granted(ctx) -> "Locating… or enter the place manually"
                            else -> "Turn on Location Services or enter the place manually"
                        },
                        color = Cream, style = body(14),
                    )
                }
                Field(place, { place = it }, if (apb) "Where you last had both, e.g. Creekside gondola" else "Add a hint, e.g. on the fence post")
            }

            error?.let { Text(it, color = Red, style = body(13)) }
            PrimaryButton(if (busy) "Posting…" else if (apb) "Put out the APB" else "Post it", enabled = !busy && photo != null && (Loc.current != null || place.isNotBlank())) {
                if (Session.agreedTerms) submit() else showTerms = true
            }
            Text("Exact location is kept private. The world sees it to about 100 m.", color = CreamDim, style = body(12))
        }
    }

    if (showTerms) AlertDialog(
        onDismissRequest = { showTerms = false },
        title = { Text("One rule: gloves only") },
        text = { Text("No offensive, abusive or private content, and no recognisable people without their OK. Posts that break the Terms of Use are removed and the poster is blocked.") },
        confirmButton = { TextButton({ showTerms = false; Session.agreedTerms = true; submit() }) { Text("Agree and post") } },
        dismissButton = {
            Row {
                TextButton({ openUrl(ctx, SITE + "terms.html") }) { Text("Read the terms") }
                TextButton({ showTerms = false }) { Text("Cancel") }
            }
        },
    )
}

@Composable
private fun IconLink(icon: androidx.compose.ui.graphics.vector.ImageVector, text: String, onClick: () -> Unit) {
    Row(Modifier.clickable(onClick = onClick).padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(20.dp), tint = Gold)
        Text(text, color = Gold, style = body(15, FontWeight.Medium))
    }
}

@Composable
private fun PostedView(s: Sighting, onDone: () -> Unit) {
    val ctx = LocalContext.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp, Alignment.CenterVertically)) {
        GloveMark(100.dp)
        Text(if (s.apb) "THE APB IS OUT" else "IT'S ON THE MAP", color = Gold, style = display(40, 2.0))
        Text(
            if (s.apb) "Every spotter nearby can see it. Now share it where you lost it: local groups, the resort, your feed."
            else "Now tell the world. Every share is one more chance its owner sees it.",
            color = CreamDim, style = body(15), textAlign = TextAlign.Center,
        )
        SightingPhoto(s, Modifier.size(220.dp).clip(RoundedCornerShape(16.dp)))
        Text(s.caption, color = Cream, style = body(16, FontWeight.SemiBold), textAlign = TextAlign.Center)
        PrimaryButton("Share to Instagram & friends") { share(ctx, s) }
        Text("Done", Modifier.clickable(onClick = onDone).padding(8.dp), color = Cream, style = body(16, FontWeight.SemiBold))
        Spacer(Modifier.height(8.dp))
    }
}
