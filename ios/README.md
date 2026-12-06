# One Glove iOS

SwiftUI, iOS 17+, Supabase backend. The Xcode project is generated, not committed.

## First build (on the Mac)

```bash
brew install xcodegen                      # once
cd "/Users/watchkeeper/Git Hub repo/one-glove/ios"
cp Secrets.xcconfig.example Secrets.xcconfig   # fill in SUPABASE_URL, SUPABASE_ANON_KEY, DEVELOPMENT_TEAM
xcodegen generate
open OneGlove.xcodeproj
```

Xcode resolves the `supabase-swift` package on first open. Run on a real device: the camera, Vision hand-pose and Sign in with Apple don't work in the simulator.

## What's in here

| Path | What |
|---|---|
| `OneGlove/App/OneGloveApp.swift` | Entry point, Supabase client, config from Secrets.xcconfig |
| `OneGlove/Theme/Theme.swift` | Good Vibrations palette, Bebas Neue + Work Sans, the glove mark drawn in code |
| `OneGlove/Models/Models.swift` | Post, Match, Message, Reunion, Profile (Codable, matches the SQL) |
| `OneGlove/Services/API.swift` | All Supabase calls; SessionStore (Sign in with Apple) |
| `OneGlove/Services/Vision.swift` | Subject lift, hand chirality, 768-d feature print; CoreLocation |
| `OneGlove/Views/RootView.swift` | Tabs: The Wall, Matches, Me |
| `OneGlove/Views/PostFlowView.swift` | Witness Report (found) and Open a Case (lost), camera/library |
| `OneGlove/Views/CaseViews.swift` | Case File, Matches, Match detail (confirm / chat / handoff), Reunion card, Missing poster renderer |

Backend: `../supabase/migrations/0001_init.sql` then `0002_app.sql`, then the seed.

## Known ceilings (ponytail)
- No push notifications yet: Matches tab is pull-to-refresh. Add APNs via an Edge Function on `matches` insert.
- App Clip target not yet added; `project.yml` is where it goes.
- Embedding is Apple's feature print, not CLIP. Swap when match quality says so.
- First compile against the live `supabase-swift` API may need a line or two adjusted; the code was syntax-checked but not type-checked on a Mac.
