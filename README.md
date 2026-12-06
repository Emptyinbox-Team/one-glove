# One Glove

A missing-persons bureau for gloves. Post a lost glove or a found glove, get matched with its other half nearby, share the reunion. iOS (SwiftUI) + Supabase. Worldwide launch, Whistler as the first proving town.

## Start here
- **Product brief** — `docs/brief.md`
- **Walkthrough deck** — open `docs/walkthrough.html` in a browser (arrow keys to advance)
- **Live MVP (web app)** — https://emptyinbox-team.github.io/one-glove/ (source: `web/`, served from `docs/`). Demo mode until `config.js` has Supabase values.
- **Brand vote (closed)** — https://emptyinbox-team.github.io/one-glove/vote/
- **Master Plan v2** — capture-first reframe: architecture, Instagram reality, safeguarding, commercial hooks (living doc in the One Glove Claude project)
- **iOS app (v0.1, native, parked)** — `ios/` (SwiftUI; superseded by the web app for v1, kept for a native shell later)
- **Backend** — `supabase/` schema, RLS, matching RPCs + 20-case demo seed (`supabase/README.md`)
- **Brand** — `brand/` mark and lockup as SVG + 1024px PNG (Good Vibrations, locked 1 Dec 2026)

## Status
Brand locked (Good Vibrations). Web MVP built: Home, Found, Lost, Map, Community + hidden admin queue; runs on embedded demo data, switches to Supabase when configured. Backend v2 schema in `supabase/migrations/0010_v2_sightings.sql` (verified locally; not yet applied to a live project). Launch target February 2027.
