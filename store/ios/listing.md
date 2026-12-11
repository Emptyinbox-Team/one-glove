# One Glove — App Store listing package (iOS 1.0.0)

Prepared 2026-12-07. Paste these into App Store Connect. Screenshots are in `store/ios/screenshots/`.

## App record

| Field | Value |
|---|---|
| Name | One Glove |
| Bundle ID | app.oneglove.ios |
| SKU | oneglove-ios |
| Primary language | English (Canada) |
| Primary category | Lifestyle |
| Secondary category | Social Networking |
| Price | Free, all countries |
| Copyright | 2026 Watchkeeper Technologies Inc. |
| Version / build | 1.0.0 (1) |
| Devices | iPhone only, iOS 17 or later |

## URLs

- Privacy Policy: https://oneglove.cloud/privacy.html
- Support: https://oneglove.cloud/support.html
- Marketing: https://oneglove.cloud/
- Terms of Use (put in the description or the EULA field): https://oneglove.cloud/terms.html

The app reads the same base URL from `Config.site` in `OneGloveApp.swift`.

## Subtitle (29 of 30)

Lost & found gloves, reunited

## Promotional text (can change without review)

Found a lonely glove? Photograph it where it lies. Lost one? Search the map. One Glove gets them back together.

## Description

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
Every glove gets a poster made for Instagram. Share it with #OneGlove so the right person sees it.

PRIVATE BY DESIGN
Exact locations are never shown. The world sees a glove to about 100 metres. No ads, no tracking.

One Glove is free. Mittens count.

Terms of Use: https://oneglove.cloud/terms.html

## Keywords (98 of 100)

mitten,ski,snowboard,winter,resort,chairlift,missing,map,apb,property,owner,return,belongings,snow

Apple already indexes every word in the name and subtitle (One, Glove, Lost, Found, Gloves, Reunited), so repeating them here wastes characters. No spaces after commas; singulars cover plurals.

## What's New

First release.

## Screenshots (iPhone 6.9", 1320 x 2868)

Upload the captioned versions in `store/ios/framed/` (built by `python3 store/ios/frame.py` from the raw captures in `screenshots/`), in this order:

| File | Screen | Header |
|---|---|---|
| 01-home.png | Home | Found one? Lost one? / Start here. |
| 02-map.png | World map | Every lonely glove / on one map. |
| 03-gloves.png | Gloves wall | Every glove / has a story. |
| 04-detail.png | Glove detail | Spot yours. / Claim it. |
| 05-found.png | Found flow | Post a glove / in three taps. |
| 06-lost.png | Lost search | Lost one? / Search where you lost it. |

These show the demo seed (drawn placeholder gloves). Retake them once real glove photos are in: `bash store/ios/screenshots.sh` from the repo root, with the simulator build installed, then `python3 store/ios/frame.py`.

## App Store artwork (header and search)

Same set as Watchkeeper Celestial, in `store/ios/art/` (built by `python3 store/ios/store-art.py`). Upload in App Store Connect under the app's artwork / product page images:

| File | Use |
|---|---|
| header-3840x1646.png | Product page header |
| search-results-3840x2560.png | Search results |
| universal-5244x2950.png | Universal (all devices) |

Title block sits in the top half; the lower half is left plain for the text the App Store lays over it.

## Age rating questionnaire

- User-generated content: Yes
- Everything else (violence, sexual content, profanity, drugs, gambling, horror, medical, contests): None
- Unrestricted web access: No
- Messaging or chat: Yes if asked (owner and finder exchange claim messages)
- Made for Kids: No

## App Privacy answers (must match `PrivacyInfo.xcprivacy`)

Data used to track you: none. Tracking: No.

| Data type | Collected | Linked to user | Purpose |
|---|---|---|---|
| Photos or Videos | Yes | Yes | App functionality |
| Precise Location | Yes | Yes | App functionality |
| Other User Content (captions, claim messages) | Yes | Yes | App functionality |
| Email Address (from Sign in with Apple) | Yes | Yes | App functionality |
| User ID | Yes | Yes | App functionality |
| Device ID (random install ID) | Yes | Yes | App functionality |

## Other declarations

- Export compliance: uses only standard HTTPS encryption (`ITSAppUsesNonExemptEncryption` is false in the build).
- Advertising identifier (IDFA): not used.
- Sign-in: Sign in with Apple only, and only when claiming a glove.
- Content rights: the app shows photos posted by users and, later, Instagram posts added with credit. Answer the third-party content question accordingly.
- Account deletion: in the app at Home, bottom of the page, Delete account (shown when signed in).

## App Review notes

One Glove needs no account to browse, post, search, like or report, so no demo login is required. Sign in with Apple appears only when tapping "That's my glove" on a post.

User-generated content safeguards:
- Before a first post the user must agree to the Terms of Use, which state there is no tolerance for objectionable content.
- Every post has Report, with two options: Report this post, and Block this poster. Both remove the content from the user's device at once.
- A post is hidden for everyone automatically after two reports, and reports are reviewed within 24 hours.
- Contact: jj@watchkeeper.me, shown on the Support and Terms pages linked from the bottom of Home.

Account deletion: after signing in, scroll to the bottom of Home and tap Delete account.

Location is used only to pin where a glove was found. The exact position is stored privately and shown to others rounded to about 100 metres.

Contact for review: James Dunnigan, jj@watchkeeper.me

## Before pressing Submit

1. Apply `supabase/migrations/0012_review.sql` in the Supabase SQL editor. Until then Delete account fails and Block this poster only hides the one post.
2. Push the repo so the privacy, terms and support pages are live, and open each URL once.
3. On a phone, test end to end: post a glove (agree to terms), report and block, sign in with Apple on a claim, then delete the account.
4. Replace the demo seed with real glove photos and retake the screenshots. Reviewers reject placeholder content.
5. Done: "SPONSOR SLOT AVAILABLE" removed from Glove of the Day (2026-12-12).
6. Have the privacy policy and terms looked over. They are drafts written from what the app does, not legal advice.
7. In Xcode: Product, Archive, then Distribute App to App Store Connect. A signed archive was not made from the command line because that needs your Apple account to issue the profile.
