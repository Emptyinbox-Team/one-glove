# One Glove — Supabase

```
migrations/0001_init.sql   core schema (profiles, posts, matches, messages, reunions); needs postgis + vector
migrations/0002_app.sql    lat/lng + fuzzing trigger, case numbers, RLS, storage bucket, wall view,
                           find_matches / confirm_match / mark_reunited RPCs
seed/demo_gloves.json      20 demo posts, 6 profiles, 4 matches, 2 reunions — edit this
seed/make_seed_sql.py      python3 make_seed_sql.py > seed.sql
seed/seed.sql              generated
```

Apply order: 0001 → seed → 0002 (0002 backfills lat/lng from the seeded geographies).
Verified end to end on Postgres 16 + PostGIS 3 + pgvector, including find_matches scoring and the geo trigger.

Demo photo paths (`demo/*.jpg`) are placeholders until photos are uploaded to the `photos` bucket.
