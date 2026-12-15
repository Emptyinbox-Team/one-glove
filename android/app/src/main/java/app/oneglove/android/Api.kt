package app.oneglove.android

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialOption
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.providers.Google
import io.github.jan.supabase.auth.providers.builtin.IDToken
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Order
import io.github.jan.supabase.serializer.KotlinXSerializer
import io.github.jan.supabase.storage.Storage
import io.github.jan.supabase.storage.storage
import io.ktor.http.ContentType
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.time.Instant
import java.util.UUID

val supabase by lazy {
    createSupabaseClient(BuildConfig.SUPABASE_URL, BuildConfig.SUPABASE_ANON_KEY) {
        defaultSerializer = KotlinXSerializer(json)
        install(Postgrest)
        install(Storage)
        install(Auth)
    }
}

/** All talk to Supabase goes through here. Public reads use the fuzzed `og_wall` view and the og_* RPCs. */
object Api {
    suspend fun wall(max: Long = 300): List<Sighting> =
        supabase.from("og_wall").select { order("found_at", Order.DESCENDING); limit(max) }.decodeList()

    suspend fun search(lat: Double, lng: Double, radiusM: Int, from: Instant, to: Instant, type: String?, kind: String = "found"): List<Sighting> =
        supabase.postgrest.rpc("og_search", buildJsonObject {
            put("p_lat", lat); put("p_lng", lng); put("p_radius_m", radiusM)
            put("p_from", from.toString()); put("p_to", to.toString())
            put("p_type", type); put("p_kind", kind)
        }).decodeList()

    suspend fun stats(): Stats = supabase.postgrest.rpc("og_stats").decodeAs()

    /** Same path shape as iOS: app/<lowercase uuid>.jpg in the og-photos bucket. */
    suspend fun uploadPhoto(jpeg: ByteArray): String {
        val path = "app/${UUID.randomUUID()}.jpg"
        supabase.storage.from("og-photos").upload(path, jpeg) { contentType = ContentType.Image.JPEG }
        return path
    }

    suspend fun submit(n: NewSighting) { supabase.from("og_sightings").insert(n) }

    suspend fun toggleLike(id: String, liker: String): Int =
        supabase.postgrest.rpc("og_toggle_like", buildJsonObject { put("p_sighting", id); put("p_liker", liker) }).decodeAs()

    /** ponytail: app-lifetime scope for fire-and-forget calls (report), so closing a page doesn't cancel them. */
    val background = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    suspend fun report(id: String, reporter: String, reason: String) {
        supabase.postgrest.rpc("og_report", buildJsonObject { put("p_sighting", id); put("p_reporter", reporter); put("p_reason", reason) })
    }

    suspend fun deleteOwn(id: String, device: String): Boolean =
        supabase.postgrest.rpc("og_delete_own", buildJsonObject { put("p_id", id); put("p_device", device) }).decodeAs()

    suspend fun claim(id: String, claimant: String, message: String) {
        supabase.from("og_claims").insert(buildJsonObject { put("sighting_id", id); put("claimant_id", claimant); put("message", message) })
    }

    suspend fun queueInstagramLink(url: String, hint: String) {
        supabase.from("og_ingest_queue").insert(buildJsonObject {
            put("source", "link"); put("instagram_url", url)
            if (hint.isNotBlank()) put("place_hint", hint)
        })
    }

    /** Removes the auth user, profile, claims and messages server-side (og_delete_account, migration 0012). */
    suspend fun deleteAccount() { supabase.postgrest.rpc("og_delete_account") }
}

/** Device identity, local likes, local hides, and the optional signed-in user (needed only to claim). */
object Session {
    private lateinit var prefs: SharedPreferences
    var userId by mutableStateOf<String?>(null); private set
    var liked by mutableStateOf(setOf<String>()); private set
    var hidden = setOf<String>(); private set          // reported post ids and blocked poster hashes
    /** Stable anonymous id: likes, reports and posting work without an account. */
    lateinit var deviceId: String; private set
    val liker get() = userId ?: deviceId
    var agreedTerms: Boolean
        get() = prefs.getBoolean("agreedTerms", false)
        set(v) = prefs.edit().putBoolean("agreedTerms", v).apply()

    fun init(ctx: Context) {
        prefs = ctx.getSharedPreferences("oneglove", Context.MODE_PRIVATE)
        deviceId = prefs.getString("deviceId", null) ?: UUID.randomUUID().toString().also { prefs.edit().putString("deviceId", it).apply() }
        liked = prefs.getStringSet("liked", emptySet()).orEmpty().toSet()
        hidden = prefs.getStringSet("hidden", emptySet()).orEmpty().toSet()
        mine = prefs.getStringSet("mine", emptySet()).orEmpty().toSet()
    }

    /** Posts made from this install, so the poster can delete them without an account. */
    var mine: Set<String> = emptySet(); private set
    fun remember(id: String) { mine = mine + id; prefs.edit().putStringSet("mine", mine).apply() }
    fun isMine(id: String) = id in mine

    fun setLiked(id: String, on: Boolean) {
        liked = if (on) liked + id else liked - id
        prefs.edit().putStringSet("liked", liked).apply()
    }

    fun hide(vararg keys: String) {
        hidden = hidden + keys
        prefs.edit().putStringSet("hidden", hidden).apply()
    }

    /** Follows the Supabase session (restored from disk at launch, set by sign-in, cleared by sign-out). */
    suspend fun watchAuth() {
        try { supabase.auth.sessionStatus.collect { userId = supabase.auth.currentUserOrNull()?.id } }
        catch (e: CancellationException) { throw e }
        catch (e: Exception) { /* no Supabase config: stay signed out */ }
    }

    /** Google sign-in via Credential Manager, then Supabase signInWithIdToken. Needs GOOGLE_WEB_CLIENT_ID. */
    suspend fun signInWithGoogle(activity: Context) {
        val rawNonce = UUID.randomUUID().toString()
        val hashed = MessageDigest.getInstance("SHA-256").digest(rawNonce.toByteArray()).joinToString("") { "%02x".format(it) }
        val option = GetGoogleIdOption.Builder().setFilterByAuthorizedAccounts(false)
            .setServerClientId(BuildConfig.GOOGLE_WEB_CLIENT_ID).setNonce(hashed).build()
        val manager = CredentialManager.create(activity)
        suspend fun get(o: CredentialOption) =
            manager.getCredential(activity, GetCredentialRequest.Builder().addCredentialOption(o).build()).credential
        // No Google account on the device: fall back to Google's own sign-in screen, which can add one.
        val credential = try { get(option) } catch (e: NoCredentialException) {
            get(GetSignInWithGoogleOption.Builder(BuildConfig.GOOGLE_WEB_CLIENT_ID).setNonce(hashed).build())
        }
        val token = GoogleIdTokenCredential.createFrom(credential.data).idToken
        supabase.auth.signInWith(IDToken) { idToken = token; provider = Google; nonce = rawNonce }
    }

    suspend fun signOut() { runCatching { supabase.auth.signOut() }; userId = null }

    suspend fun deleteAccount() {
        Api.deleteAccount()
        runCatching { supabase.auth.signOut() }   // the server session is already gone
        userId = null
    }
}

/** One in-memory copy of the public wall, shared by every tab. */
object Wall {
    var sightings by mutableStateOf(listOf<Sighting>()); private set
    var stats by mutableStateOf(Stats()); private set
    var loading by mutableStateOf(false); private set
    var error by mutableStateOf<String?>(null); private set
    val gloveOfDay get() = sightings.firstOrNull { it.isGloveOfDay != null } ?: sightings.firstOrNull()

    suspend fun load() {
        loading = true
        try {
            sightings = Api.wall().filterNot(::isHidden)
            runCatching { Api.stats() }.onSuccess { stats = it }
            error = null
        } catch (e: CancellationException) { throw e }
        catch (e: Exception) { error = "Can't reach the glove network. ${e.message}" }
        finally { loading = false }
    }

    fun insert(s: Sighting) { sightings = listOf(s) + sightings; stats = stats.copy(sightings = stats.sightings + 1) }
    fun update(s: Sighting) { sightings = sightings.map { if (it.id == s.id) s else it } }

    // Reader-side moderation: a reported post or a blocked poster disappears from this device at once.
    fun isHidden(s: Sighting) = s.id in Session.hidden || (s.poster != null && s.poster in Session.hidden)
    fun hide(s: Sighting, poster: Boolean = false) {
        if (poster && s.poster != null) Session.hide(s.id, s.poster) else Session.hide(s.id)
        sightings = sightings.filterNot(::isHidden)
    }
}

/** Decode a camera/gallery photo the right way up, at most 1600 px on the long side (same as iOS). */
fun loadPhoto(ctx: Context, uri: Uri, maxSide: Int = 1600): Bitmap? =
    // ImageDecoder first: handles HEIC/HEIF, applies EXIF orientation itself, and downsamples before allocating.
    (if (android.os.Build.VERSION.SDK_INT >= 28) runCatching {
        android.graphics.ImageDecoder.decodeBitmap(android.graphics.ImageDecoder.createSource(ctx.contentResolver, uri)) { d, info, _ ->
            d.allocator = android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE
            val longest = maxOf(info.size.width, info.size.height)
            if (longest > maxSide) { val k = maxSide.toFloat() / longest; d.setTargetSize((info.size.width * k).toInt(), (info.size.height * k).toInt()) }
        }
    }.getOrNull() else null) ?: loadPhotoLegacy(ctx, uri, maxSide)

private fun loadPhotoLegacy(ctx: Context, uri: Uri, maxSide: Int): Bitmap? = runCatching {
    val cr = ctx.contentResolver
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    cr.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, bounds) }
    var sample = 1
    while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) sample *= 2   // cheap pre-shrink so a 50 MP photo fits in memory
    val raw = cr.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample }) }!!
    val degrees = cr.openInputStream(uri)!!.use {
        when (ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
    }
    val (w, h) = scaledSize(raw.width, raw.height, maxSide)
    val m = Matrix().apply { postScale(w.toFloat() / raw.width, h.toFloat() / raw.height); postRotate(degrees) }
    Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, m, true)
}.getOrNull()

fun Bitmap.jpeg(quality: Int = 85): ByteArray = ByteArrayOutputStream().also { compress(Bitmap.CompressFormat.JPEG, quality, it) }.toByteArray()
