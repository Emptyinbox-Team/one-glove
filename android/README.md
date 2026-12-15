# One Glove Android

Native Kotlin + Jetpack Compose port of the iOS app (`../ios` is the spec). Same Supabase backend, same look, same copy.
One `app` module, package `app.oneglove.android`, minSdk 26, target/compile SDK 36, portrait, dark only.

## Build (on the Mac)

```bash
cd "/Users/watchkeeper/Git Hub repo/one-glove/android"
cp secrets.properties.example secrets.properties      # once; fill in SUPABASE_URL and SUPABASE_ANON_KEY (same values as ios/Secrets.xcconfig)
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
./gradlew assembleDebug testDebugUnitTest
# APK: app/build/outputs/apk/debug/app-debug.apk
```

`local.properties` (gitignored) must point at the SDK: `sdk.dir=/Users/watchkeeper/Library/Android/sdk`.
Gradle, AGP, Kotlin and Compose versions match `gotcrew-android`, so the dependency cache is shared.

## What's in here

| File (`app/src/main/java/app/oneglove/android/`) | What |
|---|---|
| `MainActivity.kt` | Activity, tabs (Home, Map, Gloves, Lost?), floating "Found a glove" button, Home screen, legal footer |
| `Models.kt` | `Sighting` (a row of `og_wall`), `NewSighting`, `Stats`, caption and APB ideas, small pure helpers |
| `Api.kt` | Supabase client and every call; `Session` (device id, likes, hides, sign-in); `Wall` (shared list); photo downscale |
| `Location.kt` | Fused location + Geocoder (place, city, ISO country; typed-place lookup for Lost) |
| `Theme.kt` | Palette, Bebas Neue + Work Sans, the glove mark drawn in code |
| `Shared.kt` | Photo / placeholder glove art, cards, chips, text field, full-screen page, share |
| `MapAndCommunity.kt` | Google map with coloured pins; Gloves grid, country bars, Instagram link form |
| `Lost.kt` | Lost search: place, when, radius, type, results + APB call to action |
| `Detail.kt` | Sighting detail: like, share, directions, report/block, "That's my glove" claim sheet |
| `FoundFlow.kt` | Found and APB posting flow, posted confirmation |

## What James still has to provide

1. **Maps key**: Google Cloud Console > enable "Maps SDK for Android" > create an API key (restrict it to package `app.oneglove.android` + the signing SHA-1) > `MAPS_API_KEY=` in `secrets.properties`. Without it the app runs and map areas show a placeholder.
2. **Google sign-in** (only needed for "That's my glove" claims): create an OAuth **Web** client and an **Android** client (package `app.oneglove.android` + signing SHA-1) in the same Google Cloud project; enable Google in Supabase > Authentication > Providers with the Web client id (and "skip nonce check" off); put the Web client id in `GOOGLE_WEB_CLIENT_ID=`. Empty = the claim sheet says sign-in is coming soon.
3. **Upload keystore** for release builds: create one (Android Studio > Generate Signed Bundle, or `keytool`), keep it out of git, and add `keystore.properties` next to this file:
   ```
   storeFile=upload.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```
   Then `./gradlew bundleRelease`. Without the file, release builds are signed with the debug key (fine for a phone test; Google Play refuses them).
4. **Play Console listing**: app entry for `app.oneglove.android`, store text and screenshots, privacy policy URL, Data safety form (location, photos, device id), content rating, and the user-generated-content declaration (the app has report + block + a terms gate before posting).

## Known ceilings (ponytail)

- Share sends text + link only; iOS also attaches a rendered 1080x1350 poster.
- No image embedding is sent (`embedding` is null): the iOS one is Apple Vision's feature print.
- Google sign-in path is written but has never run: it needs the OAuth client above.
- State lives in plain objects (`Wall`, `Session`, `Loc`), no ViewModel: fine for a portrait-only, single-activity app; an open form is lost if Android kills the process in the background.
- Release build minifies with R8; it has been compiled but not exercised on a device.
