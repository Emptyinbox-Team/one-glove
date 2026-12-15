@file:OptIn(ExperimentalMaterial3Api::class)

package app.oneglove.android

import android.graphics.Bitmap
import android.graphics.Paint
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.google.android.gms.maps.CameraUpdateFactory
import com.google.android.gms.maps.model.BitmapDescriptor
import com.google.android.gms.maps.model.BitmapDescriptorFactory
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.LatLngBounds
import com.google.maps.android.compose.Circle
import com.google.maps.android.compose.ComposeMapColorScheme
import com.google.maps.android.compose.GoogleMap
import com.google.maps.android.compose.MapUiSettings
import com.google.maps.android.compose.Marker
import com.google.maps.android.compose.rememberCameraPositionState
import com.google.maps.android.compose.rememberUpdatedMarkerState
import kotlinx.coroutines.launch
import kotlin.math.cos

// MARK: - Maps

/** Same pin colours as iOS: red unclaimed, gold claimed, green reunited, blue APB. */
fun pinColor(s: Sighting) = when {
    s.apb -> Blue
    s.status == "reunited" -> Green
    s.status == "claimed" -> Gold
    else -> Red
}

private val pinIcons = HashMap<Int, BitmapDescriptor>()

/** 18 dp dot with a white ring. Only call from inside GoogleMap content (the Maps SDK must be initialised). */
private fun pinIcon(color: Color, density: Float): BitmapDescriptor = pinIcons.getOrPut(color.toArgb()) {
    val d = (18 * density).toInt()
    val bmp = Bitmap.createBitmap(d, d, Bitmap.Config.ARGB_8888)
    val canvas = android.graphics.Canvas(bmp)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    paint.color = android.graphics.Color.WHITE
    canvas.drawCircle(d / 2f, d / 2f, d / 2f, paint)
    paint.color = color.toArgb()
    canvas.drawCircle(d / 2f, d / 2f, d / 2f - 2 * density, paint)
    BitmapDescriptorFactory.fromBitmap(bmp)
}

/** A square of [halfM] metres either side of the centre. */
private fun boundsAround(c: LatLng, halfM: Double): LatLngBounds {
    val dLat = halfM / 111_320.0
    val dLng = halfM / (111_320.0 * cos(Math.toRadians(c.latitude)).coerceAtLeast(0.01))
    return LatLngBounds(LatLng(c.latitude - dLat, c.longitude - dLng), LatLng(c.latitude + dLat, c.longitude + dLng))
}

/**
 * One map for all three uses: the world map (no centre: fits every pin), the Lost results map (centre + radius ring + pins)
 * and the Detail mini map (centre + ring, no gestures). Without MAPS_API_KEY it draws a placeholder instead of the SDK map.
 */
@Composable
fun GloveMap(modifier: Modifier, rows: List<Sighting>, center: LatLng? = null, halfSpanM: Double = 0.0, ringM: Double = 0.0,
             interactive: Boolean = true, onTap: (Sighting) -> Unit = {}) {
    if (BuildConfig.MAPS_API_KEY.isBlank()) {
        Box(modifier.background(Card), contentAlignment = Alignment.Center) {
            Text("Map needs a Google Maps key\n(MAPS_API_KEY in secrets.properties)", color = CreamDim, style = body(12), textAlign = TextAlign.Center)
        }
        return
    }
    val camera = rememberCameraPositionState()
    var loaded by remember { mutableStateOf(false) }
    val bounds = remember(rows, center, halfSpanM) {
        when {
            center != null -> boundsAround(center, halfSpanM)
            rows.isEmpty() -> null
            else -> LatLngBounds.builder().apply { rows.forEach { include(LatLng(it.lat, it.lng)) } }.build()
        }
    }
    LaunchedEffect(loaded, bounds) {
        if (!loaded || bounds == null) return@LaunchedEffect
        val span = (bounds.northeast.longitude - bounds.southwest.longitude).let { if (it < 0) it + 360 else it }
        // ponytail: pins further apart than a phone-width map can show (e.g. Davos + New Zealand) used to centre on the
        // empty middle. Open on the newest sighting at continent zoom instead; cluster-aware framing if this isn't enough.
        if (center == null && span > 120) camera.move(CameraUpdateFactory.newLatLngZoom(LatLng(rows.first().lat, rows.first().lng), 4f))
        else camera.move(CameraUpdateFactory.newLatLngBounds(bounds, if (center != null) 0 else 80))
    }
    val density = LocalDensity.current.density
    GoogleMap(
        modifier, cameraPositionState = camera, onMapLoaded = { loaded = true }, mapColorScheme = ComposeMapColorScheme.DARK,
        uiSettings = MapUiSettings(
            zoomControlsEnabled = false, mapToolbarEnabled = false, compassEnabled = false, myLocationButtonEnabled = false,
            scrollGesturesEnabled = interactive, zoomGesturesEnabled = interactive, rotationGesturesEnabled = false, tiltGesturesEnabled = false,
        ),
    ) {
        if (center != null && ringM > 0) Circle(center = center, radius = ringM, fillColor = Gold.copy(alpha = 0.15f), strokeColor = Gold, strokeWidth = 3f)
        rows.forEach { s ->
            key(s.id) {
                Marker(state = rememberUpdatedMarkerState(LatLng(s.lat, s.lng)), icon = pinIcon(pinColor(s), density), anchor = Offset(0.5f, 0.5f),
                    onClick = { onTap(s); true })
            }
        }
    }
}

@Composable
fun MapScreen(onSelect: (Sighting) -> Unit) {
    Box(Modifier.fillMaxSize()) {
        GloveMap(Modifier.fillMaxSize(), Wall.sightings, onTap = onSelect)
        Row(Modifier.align(Alignment.TopStart).padding(12.dp).clip(CircleShape).background(Black.copy(alpha = 0.85f)).padding(10.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            listOf(Red to "Unclaimed", Gold to "Claimed", Green to "Reunited", Blue to "APB").forEach { (color, text) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    Box(Modifier.size(9.dp).clip(CircleShape).background(color))
                    Text(text, color = Cream, style = body(12))
                }
            }
        }
    }
}

// MARK: - Community (all gloves)

@Composable
fun CommunityScreen(onSelect: (Sighting) -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var igLink by remember { mutableStateOf("") }
    var igHint by remember { mutableStateOf("") }
    val full: (androidx.compose.foundation.lazy.grid.LazyGridItemSpanScope.() -> GridItemSpan) = { GridItemSpan(maxLineSpan) }

    PullToRefreshBox(Wall.loading, { scope.launch { Wall.load() } }) {
        LazyVerticalGrid(GridCells.Fixed(2), Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 16.dp, top = 16.dp, end = 16.dp, bottom = 96.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            item(span = full) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text("LONELY GLOVES OF THE WORLD", color = Gold, style = display(34, 1.5))
                    Text("Every glove has a story. Tap one. Like it. Share it. ${Wall.stats.sightings} and counting.", color = CreamDim, style = body(14))
                }
            }
            items(Wall.sightings, key = { it.id }) { s -> SightingCard(s) { onSelect(s) } }
            val byCountry = Wall.stats.byCountry
            if (byCountry.isNotEmpty()) item(span = full) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SectionHeader("By country")
                    val top = byCountry.maxOf { it.n }.coerceAtLeast(1)
                    byCountry.take(8).forEach { c ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("${flag(c.country)} ${c.country}", Modifier.width(70.dp), color = Cream, style = body(13))
                            Box(Modifier.weight(1f).height(10.dp)) { Box(Modifier.fillMaxWidth(c.n / top.toFloat()).fillMaxHeight().background(Gold)) }
                            Text("${c.n}", Modifier.width(30.dp), color = Cream, style = body(13, FontWeight.SemiBold), textAlign = TextAlign.End)
                        }
                    }
                }
            }
            item(span = full) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SectionHeader("Seen one on Instagram?")
                    Text("Paste the post link. We'll add it to the map with credit to the poster.", color = CreamDim, style = body(13))
                    Field(igLink, { igLink = it }, "https://www.instagram.com/p/…", url = true)
                    Field(igHint, { igHint = it }, "Where was it? (optional)")
                    PrimaryButton("Send it in", enabled = "instagram.com/" in igLink) {
                        scope.launch {
                            try { Api.queueInstagramLink(igLink.trim(), igHint.trim()); igLink = ""; igHint = ""; toast(ctx, "Thanks! It's in the queue.") }
                            catch (e: Exception) { toast(ctx, "Couldn't send: ${e.message}") }
                        }
                    }
                }
            }
        }
    }
}
