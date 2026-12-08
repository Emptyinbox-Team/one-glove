# One Glove — Google Play listing package (Android 1.0.0)

Prepared 2026-12-08. Paste these into Play Console. Graphics are in `store/android/`. Copy matches the iOS listing (`store/ios/listing.md`) so the two stores read the same.

## App record

| Field | Value |
|---|---|
| App name (30) | One Glove |
| Package | app.oneglove.android |
| Default language | English (Canada) – en-CA |
| App or game | App |
| Free or paid | Free |
| Category | Lifestyle |
| Tags | Lost & found, Social, Winter sports |
| Developer | Watchkeeper Technologies Inc. (Play developer account) |
| Version | versionCode 1, versionName 1.0.0 |
| Min / target SDK | 26 (Android 8.0) / 36 |
| Form factors | Phone, portrait. Tablets: not optimised, leave unchecked for now |

## URLs and contact

- Privacy policy: https://oneglove.cloud/privacy.html
- Website: https://oneglove.cloud/
- Support email (public): jj@watchkeeper.me
- Terms: https://oneglove.cloud/terms.html (link it in the full description)

## Short description (78 of 80)

Found a lonely glove? Post it. Lost one? Search the map. Let's reunite them.

## Full description (Play allows 4,000)

Every winter, millions of gloves end up alone on fence posts, chairlifts and pavements. One Glove gets them home.

FOUND A GLOVE?
Photograph it where it lies and post it in three taps. No account needed. Leave it there; its owner comes to it.

LOST A GLOVE?
Tell One Glove where and when you last had both, and see every glove found nearby, nearest first.

STILL MISSING?
Put out an APB with a photo of the glove you still have. Spotters nearby know what to look for.

THE WORLD MAP
Every lonely glove on one map: unclaimed, claimed and reunited.

THAT'S MY GLOVE
Spot yours, claim it, and get connected with the person who found it.

SHARE IT
Share any glove with #OneGlove so the right person sees it.

PRIVATE BY DESIGN
Exact locations are never shown. The world sees a glove to about 100 metres. No ads, no tracking.

One Glove is free. Mittens count.

Terms of Use: https://oneglove.cloud/terms.html
Privacy: https://oneglove.cloud/privacy.html

## Graphics

| Asset | Spec | File |
|---|---|---|
| App icon | 512 × 512 PNG, 32-bit, no alpha needed | `icon-512.png` |
| Feature graphic | 1024 × 500 PNG/JPG | `feature-graphic.png` |
| Phone screenshots | 2–8, 16:9 to 9:16, min 320 px, max 3840 px. Ours: 1080 × 2400 | `screenshots/01-home.png` … `06-lost.png` |
| 7" / 10" tablet screenshots | optional, skip for 1.0 | — |
| Promo video | optional | — |

Screenshot captions (add as text overlays only if you want; Play shows them bare):

| File | Screen | Caption |
|---|---|---|
| 01-home.png | Home | Found one? Lost one? Start here. |
| 02-map.png | World map | Every lonely glove, on one map. |
| 03-gloves.png | Gloves wall | Lonely gloves of the world. |
| 04-detail.png | Glove detail | Spot yours and claim it. |
| 05-found.png | Found flow | Post a glove in three taps. |
| 06-lost.png | Lost search | Search where you lost it. |

Screenshots show the demo seed (drawn placeholder gloves). Retake once real glove photos are in: `bash store/android/screenshots.sh` from the repo root with the `og` emulator installed.

## Policy declarations (App content section)

**Privacy policy:** https://oneglove.cloud/privacy.html

**Ads:** No, the app does not contain ads.

**App access:** All functionality is available without special access. No login required to browse, post, search, like or report. Google sign-in appears only when tapping "That's my glove" to claim a post. (Choose "All or some functionality is restricted" = No.)

**Content rating questionnaire (IARC):** category Social / Communication.
- User-generated content: Yes. Users can post photos and short text; users can message each other (claim messages between owner and finder, relayed, no contact details).
- Does the app let users interact or exchange content: Yes.
- Shares location with other users: Yes, approximate only (rounded to ~100 m). State this.
- Violence, sexuality, language, controlled substances, gambling, horror: None.
- Expected rating: Everyone / PEGI 3 with an "Users Interact, Shares Location" descriptor.

**Target audience and content:** 18 and over is simplest (avoids the Families policy). The app is not designed for children. If you choose 13+, you must answer the child-appeal questions; the glove art is playful but the app is not child-directed.

**News app:** No. **COVID-19 contact tracing/status:** No. **Data safety:** see below. **Government apps:** No. **Financial features:** None. **Health:** None.

**Advertising ID:** the app does not use the advertising ID (no ad SDKs, no analytics SDKs). Declare "No".

**User-generated content policy compliance (required because UGC = Yes):**
- Terms of Use agreed before the first post; they state zero tolerance for objectionable content.
- In-app Report on every post (Report this post / Block this poster); both hide the content on that device immediately.
- Automatic hide for everyone after two reports; reports reviewed within 24 hours.
- Account deletion in the app (Home, bottom, when signed in) and on the web: https://oneglove.cloud/support.html.

## Data safety form

Collection and security: data is encrypted in transit (HTTPS). Users can request deletion (in-app Delete account, or email). No data is shared with third parties for advertising. Data is not processed ephemerally.

| Data type | Collected | Shared | Required or optional | Purpose |
|---|---|---|---|---|
| Location → Precise location | Yes | No | Required to post, optional to search | App functionality |
| Photos and videos → Photos | Yes | No | Required to post | App functionality |
| Personal info → Email address | Yes (only via Google sign-in for claims) | No | Optional | App functionality, account management |
| Personal info → User IDs | Yes (account id after sign-in) | No | Optional | App functionality |
| Messages → Other in-app messages (claim messages) | Yes | No | Optional | App functionality |
| App info → Other user-generated content (captions) | Yes | No | Required to post | App functionality |
| Device or other IDs | Yes (random install id, not the advertising id) | No | Required | App functionality (likes, reports, "my posts") |

Shared with third parties: None. (Supabase and Google Maps are service providers processing on our behalf, which Play treats as not "shared".) Note: the Maps SDK fetches tiles from Google; disclose nothing extra, it's covered by "service provider".

## Release

1. **Signing:** Play App Signing (recommended). Create the upload key once: `keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`, keep it out of git, add `android/keystore.properties` (see `android/README.md`). Then `./gradlew bundleRelease` → `app/build/outputs/bundle/release/app-release.aab`.
2. **Maps key:** `MAPS_API_KEY` must be restricted to `app.oneglove.android` + the **Play App Signing** SHA-1 (shown in Play Console → Setup → App signing) in addition to the upload key SHA-1, or maps will be blank in the store build.
3. **Google sign-in:** add an OAuth Android client with the Play App Signing SHA-1 too, otherwise claims fail only in the store build.
4. Create the app in Play Console → fill Store listing, App content (every section above), then Testing → Internal testing → upload the .aab → add yourself as tester → install from the Play link and run the end-to-end test (post, report, block, claim, delete account).
5. Promote to Production. New developer accounts since late 2023 must run a closed test with 12+ testers for 14 days before production access is granted; start that test as soon as the first build is up.

## Before pressing Publish

1. Real glove photos in, demo seed drained, screenshots retaken.
2. Open all three URLs once (privacy, terms, support) from a phone.
3. Decide whether "SPONSOR SLOT AVAILABLE" stays for 1.0.
4. Privacy policy and terms reviewed by a human.
