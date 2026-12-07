package app.oneglove.android

import android.text.format.DateUtils
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.OffsetDateTime
import java.util.Locale
import kotlin.math.roundToInt

const val SITE = "https://emptyinbox-team.github.io/one-glove/"   // ponytail: swap for https://oneglove.app/ when the domain is live
const val SHARE_BASE = SITE + "app/#/g/"   // the web app lives under app/; the site root is the marketing page

/** coerceInputValues: a null caption falls back to the default. encodeDefaults: status and source must be sent for the insert policy. */
val json = Json { ignoreUnknownKeys = true; coerceInputValues = true; encodeDefaults = true }

/** Database value to label, same order as iOS. */
val gloveTypes = listOf(
    "glove" to "Glove", "mitten" to "Mitten", "ski" to "Ski glove", "leather" to "Leather",
    "knit" to "Knitted", "work" to "Work glove", "kids" to "Kids'", "other" to "Other",
)
fun gloveLabel(type: String) = gloveTypes.firstOrNull { it.first == type }?.second ?: "Other"

/** A row of the public `og_wall` view (location already fuzzed to ~100 m server-side). kind "lost" = APB. */
@Serializable
data class Sighting(
    val id: String,
    val kind: String = "found",
    val reward: String? = null,
    @SerialName("photo_path") val photoPath: String,
    val caption: String = "",
    @SerialName("glove_type") val gloveType: String = "glove",
    val colours: List<String> = emptyList(),
    val lat: Double,
    val lng: Double,
    val place: String? = null,
    val city: String? = null,
    val country: String? = null,
    @SerialName("found_at") val foundAt: String,
    val status: String = "live",
    val source: String? = null,
    @SerialName("instagram_url") val instagramUrl: String? = null,
    @SerialName("instagram_handle") val instagramHandle: String? = null,
    @SerialName("likes_count") val likesCount: Int = 0,
    @SerialName("is_glove_of_day") val isGloveOfDay: String? = null,
    @SerialName("distance_m") val distanceM: Int? = null,   // only from og_search
    val poster: String? = null,                             // og_wall only: anonymous hash of who posted, for blocking
) {
    val apb get() = kind == "lost"
    val demoIndex get() = demoIndex(photoPath)
    /** null for demo rows: they render the placeholder art. */
    val photoUrl get() = if (photoPath.startsWith("demo/")) null else "${BuildConfig.SUPABASE_URL}/storage/v1/object/public/og-photos/$photoPath"
    val placeLine get() = listOfNotNull(place, city, country?.let(::flag)).filter { it.isNotEmpty() }.joinToString(" · ")
    val shareUrl get() = SHARE_BASE + id.lowercase()
    val foundAtMillis get() = runCatching { OffsetDateTime.parse(foundAt).toInstant().toEpochMilli() }.getOrDefault(System.currentTimeMillis())
}

/** Insert payload for `og_sightings`. The id is minted on the client because anon has no select policy on the table. */
@Serializable
data class NewSighting(
    val id: String,
    val kind: String,
    val reward: String?,
    @SerialName("photo_path") val photoPath: String,
    val caption: String,
    @SerialName("glove_type") val gloveType: String,
    val colours: List<String>,
    val lat: Double,
    val lng: Double,
    val place: String?,
    val city: String?,
    val country: String?,
    @SerialName("found_at") val foundAt: String,
    @SerialName("device_id") val deviceId: String,
    @SerialName("owner_id") val ownerId: String?,
    val embedding: String? = null,   // iOS sends an Apple Vision feature print; there is no Android equivalent
    val status: String = "live",
    val source: String = "app",
) {
    /** Local copy right after a successful post (no round trip). */
    fun toSighting() = Sighting(id = id, kind = kind, reward = reward, photoPath = photoPath, caption = caption, gloveType = gloveType,
        colours = colours, lat = lat, lng = lng, place = place, city = city, country = country, foundAt = foundAt, source = source)
}

@Serializable
data class CountryCount(val country: String, val n: Int)

@Serializable
data class Stats(
    val sightings: Int = 0,
    val apbs: Int? = null,
    val countries: Int = 0,
    val reunited: Int = 0,
    @SerialName("by_country") val byCountry: List<CountryCount> = emptyList(),
)

val apbIdeas = listOf(
    "Lost its partner. Reward: my undying gratitude.", "One glove at home, crying. Have you seen its twin?", "Missing: right hand. Last seen living its best life.",
    "Lost on the mountain. The left one refuses to go out alone.", "Dropped somewhere between hot chocolate and the gondola.", "If found, please return. It has a family.",
)

val colourOptions = listOf("black", "brown", "tan", "grey", "white", "navy", "blue", "red", "orange", "pink", "green", "yellow", "purple")

val captionIdeas = listOf(
    "Left behind. Waiting for my other half.", "Last seen enjoying après-ski.", "One glove. No plans. Just chilling.",
    "Relationship status: it's complicated.", "Currently looking for a new owner.", "Abandoned on the slopes. Send help.",
    "Living its best single life.", "Has seen things. Won't say what.", "Waving at strangers since this morning.",
    "Lost its better half. Open to offers.", "Five fingers, zero plans.", "Still here. Still fabulous.",
)

/** "CA" to the flag emoji (two regional-indicator code points). */
fun flag(iso: String) = iso.uppercase().filter { it in 'A'..'Z' }.toList().joinToString("") { String(Character.toChars(127397 + it.code)) }

/** "demo/demo-19.svg" to 19; null for real uploads. */
fun demoIndex(photoPath: String) = if (photoPath.startsWith("demo/")) photoPath.drop(10).take(2).toIntOrNull() else null

fun km(m: Int) = if (m < 1000) "$m m" else String.format(Locale.US, "%.1f km", m / 1000.0)

fun shareText(s: Sighting) = "${if (s.apb) "APB: " else ""}${s.caption} #OneGlove @oneglove ${s.shareUrl}"

/** Fit inside maxSide x maxSide keeping the aspect ratio; never upscales. */
fun scaledSize(w: Int, h: Int, maxSide: Int): Pair<Int, Int> {
    val s = minOf(1f, maxSide.toFloat() / maxOf(w, h))
    return (w * s).roundToInt() to (h * s).roundToInt()
}

fun ago(millis: Long) = DateUtils.getRelativeTimeSpanString(millis, System.currentTimeMillis(), DateUtils.MINUTE_IN_MILLIS, DateUtils.FORMAT_ABBREV_RELATIVE).toString()
