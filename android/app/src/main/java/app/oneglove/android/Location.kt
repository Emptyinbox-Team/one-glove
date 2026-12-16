package app.oneglove.android

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.concurrent.thread

/** Where the phone is, plus a reverse-geocoded place / city / ISO country for the post. */
object Loc {
    var current by mutableStateOf<Location?>(null); private set
    var placeName by mutableStateOf<String?>(null); private set   // "Village Gondola" / street
    var city by mutableStateOf<String?>(null); private set
    var country: String? = null; private set                      // ISO code
    val summary get() = listOfNotNull(placeName, city).joinToString(", ").ifEmpty { null }

    fun granted(ctx: Context) = ctx.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** No-op until the permission is granted (Found and Lost ask via [RequestLocation] when opened). */
    @SuppressLint("MissingPermission")
    fun request(ctx: Context) {
        if (!granted(ctx)) return
        val app = ctx.applicationContext
        val client = LocationServices.getFusedLocationProviderClient(app)
        fun use(l: Location) {
            current = l
            thread {   // Geocoder blocks on the network
                @Suppress("DEPRECATION")
                val a = runCatching { Geocoder(app).getFromLocation(l.latitude, l.longitude, 1)?.firstOrNull() }.getOrNull() ?: return@thread
                placeName = a.featureName?.takeIf { it.any(Char::isLetter) } ?: a.thoroughfare
                city = a.locality ?: a.subAdminArea
                country = a.countryCode
            }
        }
        // ponytail: no fix (indoors, location toggle off) used to leave "Locating…" forever; fall back to last known, then the typed place.
        client.getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, null).addOnCompleteListener { t ->
            val l = t.takeIf { it.isSuccessful }?.result
            if (l != null) use(l) else client.lastLocation.addOnSuccessListener { it?.let(::use) }
        }
    }

    /** Forward geocode a typed place for the Lost search. */
    suspend fun geocode(ctx: Context, text: String): Pair<Double, Double>? = place(ctx, text)?.let { it.latitude to it.longitude }
    suspend fun place(ctx: Context, text: String): android.location.Address? = withContext(Dispatchers.IO) {
        @Suppress("DEPRECATION")
        runCatching { Geocoder(ctx).getFromLocationName(text, 1)?.firstOrNull() }.getOrNull()
    }
}

/** Asks for location permission the first time a screen that needs it opens, then fetches. */
@androidx.compose.runtime.Composable
fun RequestLocation() {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val ask = androidx.activity.compose.rememberLauncherForActivityResult(androidx.activity.result.contract.ActivityResultContracts.RequestMultiplePermissions()) { Loc.request(ctx) }
    androidx.compose.runtime.LaunchedEffect(Unit) {
        if (Loc.granted(ctx)) Loc.request(ctx)
        else ask.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
    }
}
