@file:OptIn(ExperimentalMaterial3Api::class)

package app.oneglove.android

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.outlined.CameraAlt
import androidx.compose.material.icons.outlined.CardGiftcard
import androidx.compose.material.icons.outlined.Directions
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.google.android.gms.maps.model.LatLng
import kotlinx.coroutines.launch

@Composable
fun DetailPage(initial: Sighting, onClose: () -> Unit, onSeenIt: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var s by remember(initial.id) { mutableStateOf(initial) }
    var showClaim by remember { mutableStateOf(false) }
    var showReport by remember { mutableStateOf(false) }
    var showDelete by remember { mutableStateOf(false) }

    Page("Close", onClose) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Box {
                SightingPhoto(s, Modifier.fillMaxWidth().height(340.dp).clip(RoundedCornerShape(16.dp)))
                Chip(
                    if (s.apb) "APB · Still missing" else if (s.status == "live") "Waiting for owner" else s.status,
                    if (s.apb) Blue else pinColor(s),
                    Modifier.padding(10.dp).background(Black.copy(alpha = 0.7f)),
                )
            }
            Text(s.caption, color = Cream, style = display(30, 0.5))
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                InfoRow(Icons.Outlined.Place, s.placeLine)
                InfoRow(Icons.Outlined.Schedule, "${if (s.apb) "Last seen" else "Found"} ${ago(s.foundAtMillis)} · ${gloveLabel(s.gloveType)}${if (s.colours.isEmpty()) "" else " · " + s.colours.joinToString(", ")}")
                if (s.apb && s.reward != null) InfoRow(Icons.Outlined.CardGiftcard, "Reward: ${s.reward}")
                s.instagramHandle?.let { InfoRow(Icons.Outlined.CameraAlt, "Spotted by @$it on Instagram") }
            }

            val here = LatLng(s.lat, s.lng)
            GloveMap(Modifier.fillMaxWidth().height(160.dp).clip(RoundedCornerShape(14.dp)), emptyList(), center = here, halfSpanM = 350.0, ringM = 120.0, interactive = false)
            Text(
                if (s.apb) "Roughly where it went missing. If you spot it, post a sighting and the owner is notified."
                else "Location shown to about 100 m. If it's yours, go have a look; it was left where it was found.",
                color = CreamDim, style = body(12),
            )

            if (s.apb) PrimaryButton("I've seen it", onClick = onSeenIt)
            else if (s.status == "live" || s.status == "claimed") PrimaryButton("That's my glove") { showClaim = true }

            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                ActionButton(if (s.id in Session.liked) Icons.Filled.Favorite else Icons.Outlined.FavoriteBorder, "${s.likesCount}", Modifier.weight(1f)) {
                    scope.launch {
                        try {
                            val n = Api.toggleLike(s.id, Session.liker)
                            Session.setLiked(s.id, n > s.likesCount)
                            s = s.copy(likesCount = n); Wall.update(s)
                        } catch (e: Exception) { toast(ctx, "Couldn't like it: ${e.message}") }
                    }
                }
                ActionButton(Icons.Outlined.Share, "Share", Modifier.weight(1f)) { share(ctx, s) }
                ActionButton(Icons.Outlined.Directions, "Directions", Modifier.weight(1f)) {
                    openUrl(ctx, "https://www.google.com/maps/dir/?api=1&destination=${s.lat},${s.lng}&travelmode=walking")
                }
                ActionButton(Icons.Outlined.Flag, "Report", Modifier.weight(1f)) { showReport = true }
            }
            if (Session.isMine(s.id)) TextButton({ showDelete = true }, Modifier.fillMaxWidth()) { Text("Delete my post", color = Red) }
        }
    }

    if (showDelete) AlertDialog(
        onDismissRequest = { showDelete = false },
        title = { Text("Take this post off the map?") },
        text = { Text("This cannot be undone.") },
        confirmButton = {
            TextButton({
                showDelete = false
                scope.launch {
                    val ok = runCatching { Api.deleteOwn(s.id, Session.deviceId) }.getOrDefault(false)
                    if (ok) { Wall.hide(s); onClose() } else toast(ctx, "Couldn't remove it: not posted from this phone.")
                }
            }) { Text("Delete my post", color = Red) }
        },
        dismissButton = { TextButton({ showDelete = false }) { Text("Keep it") } },
    )

    if (showReport) AlertDialog(
        onDismissRequest = { showReport = false },
        title = { Text("Something wrong with this post?") },
        text = { Text("A reported post is hidden from you straight away and reviewed. Blocking hides everything this poster shares.") },
        confirmButton = {
            TextButton({
                showReport = false
                // ponytail: hide and close at once; the request runs on the app scope so leaving the page doesn't cancel it
                val id = s.id; val liker = Session.liker
                Wall.hide(s); onClose()
                Api.background.launch { runCatching { Api.report(id, liker, "inappropriate") } }
            }) { Text("Report this post", color = Red) }
        },
        dismissButton = { TextButton({ showReport = false; Wall.hide(s, poster = true); onClose() }) { Text("Block this poster", color = Red) } },
    )

    if (showClaim) ModalBottomSheet(onDismissRequest = { showClaim = false }, containerColor = Black, contentColor = Cream) {
        ClaimSheet(s) { message -> showClaim = false; toast(ctx, message) }
    }
}

@Composable
private fun InfoRow(icon: ImageVector, text: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(16.dp), tint = CreamDim)
        Text(text, color = CreamDim, style = body(14))
    }
}

@Composable
private fun ActionButton(icon: ImageVector, text: String, modifier: Modifier, onClick: () -> Unit) {
    Column(modifier.clip(RoundedCornerShape(12.dp)).background(Card).clickable(onClick = onClick).padding(vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Icon(icon, null, Modifier.size(20.dp), tint = Cream)
        Text(text, color = Cream, style = body(11), maxLines = 1)
    }
}

/** Claiming needs an account so the finder-side chat has a real person on it. */
@Composable
private fun ClaimSheet(s: Sighting, done: (String) -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var message by remember { mutableStateOf("I think that's mine! I lost it around there.") }
    var busy by remember { mutableStateOf(false) }
    val user = Session.userId

    Column(Modifier.padding(20.dp).navigationBarsPadding(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text("THAT'S MY GLOVE", color = Gold, style = display(34))
        when {
            user != null -> {
                Text("Tell the spotter something only the owner would know.", color = CreamDim, style = body(14))
                Field(message, { message = it }, "Message", lines = 3)
                PrimaryButton(if (busy) "Sending…" else "Send claim", enabled = !busy && message.isNotBlank()) {
                    busy = true
                    scope.launch {
                        try { Api.claim(s.id, user, message.trim()); done("Claim sent. We'll let you know.") }
                        catch (e: Exception) { toast(ctx, "Couldn't send: ${e.message}") }
                        busy = false
                    }
                }
            }
            BuildConfig.GOOGLE_WEB_CLIENT_ID.isBlank() ->
                Text("Sign-in is coming soon on Android. Until then, claim this glove from the iPhone app or the website.", color = CreamDim, style = body(14))
            else -> {
                Text("Sign in so we can connect you with the spotter and mark the reunion. Takes one tap.", color = CreamDim, style = body(14))
                PrimaryButton(if (busy) "Signing in…" else "Sign in with Google", enabled = !busy) {
                    busy = true
                    scope.launch {
                        try { Session.signInWithGoogle(ctx) } catch (e: Exception) { toast(ctx, "Sign-in failed: ${e.message}") }
                        busy = false
                    }
                }
            }
        }
    }
}
