# One Glove web app (v1 MVP)

Plain HTML/CSS/JS, no build step. Open `index.html` from any static host (GitHub Pages, Vercel, Netlify).

- `config.js` — leave Supabase values empty for demo mode (20 embedded sightings, submissions kept in the browser). Fill `SUPABASE_URL` + `SUPABASE_ANON_KEY` after applying `../supabase/migrations/0010_v2_sightings.sql` and `../supabase/seed/seed_v2.sql` to go live.
- `data.js` — one interface, two backends (demo / Supabase).
- `app.js` — the five screens + glove detail + `#/admin` ingest queue.
- `strings.js` — all copy; add a language key to localise.
- Maps: Leaflet + OpenStreetMap tiles (no key). Geocoding: Nominatim (fair-use; swap for a keyed provider at scale).

Deploy to GitHub Pages: the repo serves `docs/`, which is a copy of this folder. After editing here: `cp web/* docs/` and push.
