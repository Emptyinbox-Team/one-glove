package app.oneglove.android

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.filled.Place
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.google.android.gms.maps.model.LatLng
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

private val whens = listOf("Today", "Yesterday", "This week", "This month")

private fun whenFrom(w: String?): Instant {
    val zone = ZoneId.systemDefault()
    return when (w) {
        "Today" -> LocalDate.now().atStartOfDay(zone).toInstant()
        "Yesterday" -> LocalDate.now().minusDays(1).atStartOfDay(zone).toInstant()
        "This week" -> ZonedDateTime.now().minusDays(7).toInstant()
        else -> ZonedDateTime.now().minusMonths(1).toInstant()
    }
}

/** Lost a glove? Where and when, then gloves found nearby, nearest first. */
@Composable
fun LostScreen(onSelect: (Sighting) -> Unit, onApb: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var query by remember { mutableStateOf("") }
    var center by remember { mutableStateOf<LatLng?>(null) }
    var centerLabel by remember { mutableStateOf("") }
    var whenSel by remember { mutableStateOf<String?>("This week") }
    var radiusKm by remember { mutableFloatStateOf(10f) }
    var type by remember { mutableStateOf<String?>(null) }
    var results by remember { mutableStateOf<List<Sighting>?>(null) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) { Loc.request(ctx) }

    suspend fun search() {
        val c = center ?: return
        busy = true; error = null
        try {
            results = Api.search(c.latitude, c.longitude, (radiusKm * 1000).toInt(), whenFrom(whenSel), Instant.now().plusSeconds(3600), type).filterNot(Wall::isHidden)
        } catch (e: Exception) { error = "Search failed: ${e.message}" }
        busy = false
    }
    suspend fun geocode() {
        if (query.isBlank()) return
        busy = true; error = null
        val hit = Loc.geocode(ctx, query.trim())
        if (hit != null) { center = LatLng(hit.first, hit.second); centerLabel = query.trim(); search() } else error = "Couldn't find that place."
        busy = false
    }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp).padding(bottom = 40.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Text("LOST A GLOVE?", color = Red, style = display(36, 2.0))
        Text("Where did you last have both? Someone may already have posted it.", color = CreamDim, style = body(14))

        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Blue).clickable(onClick = onApb).padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("NOT ON THE MAP YET?", color = Color.White, style = display(24, 1.0))
            Text("Put out an All Points Bulletin. Spotters near you see what to look for, and it stays live until it comes home.", color = Color.White.copy(alpha = 0.92f), style = body(13))
            Text("POST AN APB →", color = Color.White, style = body(13, FontWeight.SemiBold, 1.5))
        }

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            // typing a new place drops the old centre so Search geocodes the new text
            Field(query, { query = it; center = null; centerLabel = "" }, "Town, resort or place", Modifier.weight(1f), onDone = { scope.launch { geocode() } })
            val here = Loc.current
            Box(Modifier.size(52.dp).alpha(if (here == null) 0.4f else 1f).clip(RoundedCornerShape(12.dp)).background(Card).clickable(enabled = here != null) {
                here?.let { center = LatLng(it.latitude, it.longitude); centerLabel = Loc.summary ?: "Near me"; query = ""; scope.launch { search() } }
            }, contentAlignment = Alignment.Center) { Icon(Icons.Filled.MyLocation, "Use my location", tint = Cream) }
        }
        if (centerLabel.isNotEmpty()) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Icon(Icons.Filled.Place, null, Modifier.size(15.dp), tint = Gold)
            Text(centerLabel, color = Gold, style = body(13))
        }

        ChipPicker(whens, { it }, whenSel) { whenSel = it }
        Column {
            Text("Within ${radiusKm.toInt()} km", color = CreamDim, style = body(13))
            Slider(radiusKm, { radiusKm = it }, valueRange = 1f..50f, steps = 48,
                colors = SliderDefaults.colors(thumbColor = Gold, activeTrackColor = Gold, inactiveTrackColor = Card, activeTickColor = Color.Transparent, inactiveTickColor = Color.Transparent))
        }
        ChipPicker(gloveTypes, { it.second }, gloveTypes.firstOrNull { it.first == type }) { type = it?.first }

        PrimaryButton(if (busy) "Searching…" else "Search", enabled = !busy && (center != null || query.isNotBlank())) {
            scope.launch { if (center == null) geocode() else search() }
        }
        error?.let { Text(it, color = Red, style = body(13)) }

        results?.let { rows ->
            if (rows.isEmpty()) {
                Column(Modifier.fillMaxWidth().padding(vertical = 24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("NOTHING YET", color = Gold, style = display(28))
                    Text("No gloves posted there in that window. Widen the radius or the dates, and check back; new sightings land all day.", color = CreamDim, style = body(14), textAlign = TextAlign.Center)
                }
            } else {
                Text("${rows.size} nearby".uppercase(), color = Cream, style = display(24, 1.0))
                center?.let { c ->
                    GloveMap(Modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(14.dp)), rows, center = c, halfSpanM = radiusKm * 1200.0, ringM = radiusKm * 1000.0, onTap = onSelect)
                }
                CardGrid(rows, onSelect)
            }
        }
    }
}
