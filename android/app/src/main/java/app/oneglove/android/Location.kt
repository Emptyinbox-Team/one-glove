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

    /** No-op until the permission is granted (the Root screen asks once at launch). */
    @SuppressLint("MissingPermission")
    fun request(ctx: Context) {
        if (!granted(ctx)) return
        val app = ctx.applicationContext
        LocationServices.getFusedLocationProviderClient(app)
            .getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, null)
            .addOnSuccessListener { l ->
                if (l == null) return@addOnSuccessListener
                current = l
                thread {   // Geocoder blocks on the network
                    @Suppress("DEPRECATION")
                    val a = runCatching { Geocoder(app).getFromLocation(l.latitude, l.longitude, 1)?.firstOrNull() }.getOrNull() ?: return@thread
                    placeName = a.featureName?.takeIf { it.any(Char::isLetter) } ?: a.thoroughfare
                    city = a.locality ?: a.subAdminArea
                    country = a.countryCode
                }
            }
    }

    /** Forward geocode a typed place for the Lost search. */
    suspend fun geocode(ctx: Context, text: String): Pair<Double, Double>? = withContext(Dispatchers.IO) {
        @Suppress("DEPRECATION")
        runCatching { Geocoder(ctx).getFromLocationName(text, 1)?.firstOrNull()?.let { it.latitude to it.longitude } }.getOrNull()
    }
}
