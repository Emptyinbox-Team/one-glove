-- One Glove v2: capture-first schema. Tables are prefixed og_ because the staging project is shared.
create extension if not exists postgis;
create extension if not exists vector;

create table if not exists og_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Glove spotter',
  country text,
  birth_year int,
  plan text not null default 'free',
  is_admin boolean not null default false,
  sightings_count int not null default 0,
  reunions_count int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists og_sightings (
  id uuid primary key default gen_random_uuid(),
  photo_path text not null,
  caption text not null default '' check (char_length(caption) <= 220),
  glove_type text not null default 'glove' check (glove_type in ('glove','mitten','ski','leather','knit','work','kids','other')),
  colours text[] not null default '{}',
  lat double precision not null,
  lng double precision not null,
  location geography(point,4326) generated always as (st_setsrid(st_makepoint(lng, lat),4326)::geography) stored,
  lat_fuzzed double precision generated always as (round(lat::numeric,3)) stored,
  lng_fuzzed double precision generated always as (round(lng::numeric,3)) stored,
  place text,
  city text,
  country text,
  found_at timestamptz not null default now(),
  status text not null default 'live' check (status in ('pending','live','claimed','reunited','archived','hidden')),
  source text not null default 'app' check (source in ('app','instagram','link','partner')),
  instagram_url text,
  instagram_handle text,
  device_id text,
  owner_id uuid references og_profiles(id),
  likes_count int not null default 0,
  reports_count int not null default 0,
  is_glove_of_day date,
  embedding vector(768),
  created_at timestamptz not null default now()
);
create index if not exists og_sightings_loc on og_sightings using gist (location);
create index if not exists og_sightings_live on og_sightings (status, found_at desc);
create unique index if not exists og_god on og_sightings (is_glove_of_day) where is_glove_of_day is not null;

create table if not exists og_ingest_queue (
  id uuid primary key default gen_random_uuid(),
  source text not null check (source in ('instagram','link')),
  instagram_url text,
  photo_url text,
  photo_path text,
  caption text,
  handle text,
  posted_at timestamptz,
  place_hint text,
  lat double precision, lng double precision,
  status text not null default 'new' check (status in ('new','approved','rejected')),
  created_at timestamptz not null default now()
);

create table if not exists og_claims (
  id uuid primary key default gen_random_uuid(),
  sighting_id uuid not null references og_sightings(id) on delete cascade,
  claimant_id uuid not null references og_profiles(id),
  message text not null check (char_length(message) <= 500),
  status text not null default 'open' check (status in ('open','reunited','closed')),
  created_at timestamptz not null default now(),
  reunited_at timestamptz,
  unique (sighting_id, claimant_id)
);

create table if not exists og_claim_messages (
  id uuid primary key default gen_random_uuid(),
  claim_id uuid not null references og_claims(id) on delete cascade,
  sender_id uuid not null references og_profiles(id),
  body text not null check (char_length(body) <= 500),
  created_at timestamptz not null default now()
);

create table if not exists og_likes (
  sighting_id uuid not null references og_sightings(id) on delete cascade,
  liker text not null,                -- user id or device id
  created_at timestamptz not null default now(),
  primary key (sighting_id, liker)
);

create table if not exists og_reports (
  id uuid primary key default gen_random_uuid(),
  sighting_id uuid not null references og_sightings(id) on delete cascade,
  reporter text not null,
  reason text,
  created_at timestamptz not null default now()
);

-- Commercial plumbing (empty in v1).
create table if not exists og_sponsors (id uuid primary key default gen_random_uuid(), name text not null, logo_url text, link text, slot text not null check (slot in ('glove_of_day','glove_of_week','feed','region')), starts_on date, ends_on date, feed_slot boolean default false);
create table if not exists og_regions (id uuid primary key default gen_random_uuid(), name text not null, kind text check (kind in ('resort','city','country')), area geography(polygon,4326), sponsor_id uuid references og_sponsors(id));
create table if not exists og_products (id uuid primary key default gen_random_uuid(), glove_type text, name text, brand text, url text, image_url text);

-- Public view: fuzzed location only, no device ids.
create or replace view og_wall as
  select id, photo_path, caption, glove_type, colours, lat_fuzzed as lat, lng_fuzzed as lng, place, city, country,
         found_at, status, source, instagram_url, instagram_handle, likes_count, is_glove_of_day, created_at
  from og_sightings where status in ('live','claimed','reunited');
grant select on og_wall to anon, authenticated;

-- Search: within radius of a point, between dates.
create or replace function og_search(p_lat double precision, p_lng double precision, p_radius_m int, p_from timestamptz, p_to timestamptz, p_type text default null)
returns table (id uuid, photo_path text, caption text, glove_type text, colours text[], lat double precision, lng double precision,
               place text, city text, country text, found_at timestamptz, status text, likes_count int, distance_m int)
language sql stable security definer set search_path = public as $$
  select s.id, s.photo_path, s.caption, s.glove_type, s.colours, s.lat_fuzzed, s.lng_fuzzed, s.place, s.city, s.country,
         s.found_at, s.status, s.likes_count, st_distance(s.location, st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography)::int
  from og_sightings s
  where s.status in ('live','claimed')
    and st_dwithin(s.location, st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography, p_radius_m)
    and s.found_at between p_from and p_to
    and (p_type is null or s.glove_type = p_type)
  order by 14 asc, s.found_at desc
  limit 200;
$$;
grant execute on function og_search(double precision,double precision,int,timestamptz,timestamptz,text) to anon, authenticated;

create or replace function og_toggle_like(p_sighting uuid, p_liker text) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if exists (select 1 from og_likes where sighting_id = p_sighting and liker = p_liker) then
    delete from og_likes where sighting_id = p_sighting and liker = p_liker;
    update og_sightings set likes_count = greatest(0, likes_count - 1) where id = p_sighting returning likes_count into n;
  else
    insert into og_likes (sighting_id, liker) values (p_sighting, p_liker);
    update og_sightings set likes_count = likes_count + 1 where id = p_sighting returning likes_count into n;
  end if;
  return n;
end $$;
grant execute on function og_toggle_like(uuid,text) to anon, authenticated;

create or replace function og_report(p_sighting uuid, p_reporter text, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into og_reports (sighting_id, reporter, reason) values (p_sighting, p_reporter, p_reason);
  update og_sightings set reports_count = reports_count + 1,
    status = case when reports_count + 1 >= 2 and status = 'live' then 'hidden' else status end
  where id = p_sighting;
end $$;
grant execute on function og_report(uuid,text,text) to anon, authenticated;

create or replace function og_reunite(p_claim uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c og_claims%rowtype;
begin
  select * into c from og_claims where id = p_claim;
  if c.id is null then return; end if;
  update og_claims set status = 'reunited', reunited_at = now() where id = p_claim;
  update og_sightings set status = 'reunited' where id = c.sighting_id;
  update og_profiles set reunions_count = reunions_count + 1 where id = c.claimant_id;
end $$;
grant execute on function og_reunite(uuid) to authenticated;

create or replace function og_stats() returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'sightings', (select count(*) from og_sightings where status <> 'hidden'),
    'countries', (select count(distinct country) from og_sightings where country is not null),
    'reunited', (select count(*) from og_sightings where status = 'reunited'),
    'by_country', (select coalesce(json_agg(json_build_object('country', country, 'n', n) order by n desc), '[]'::json)
                   from (select country, count(*) n from og_sightings where country is not null and status <> 'hidden' group by country limit 20) t));
$$;
grant execute on function og_stats() to anon, authenticated;

-- Profiles auto-created on sign-up.
create or replace function og_handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into og_profiles (id, display_name) values (new.id, coalesce(new.raw_user_meta_data->>'name', 'Glove spotter')) on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists og_on_auth_user_created on auth.users;
create trigger og_on_auth_user_created after insert on auth.users for each row execute function og_handle_new_user();

-- RLS
alter table og_profiles enable row level security;
alter table og_sightings enable row level security;
alter table og_ingest_queue enable row level security;
alter table og_claims enable row level security;
alter table og_claim_messages enable row level security;
alter table og_likes enable row level security;
alter table og_reports enable row level security;
alter table og_sponsors enable row level security;
alter table og_regions enable row level security;
alter table og_products enable row level security;

create policy "og profiles public" on og_profiles for select using (true);
create policy "og own profile" on og_profiles for update using (auth.uid() = id);
create policy "og anyone submits" on og_sightings for insert to anon, authenticated with check (status = 'live' and source = 'app');
create policy "og owner reads exact" on og_sightings for select to authenticated using (owner_id = auth.uid() or exists (select 1 from og_profiles p where p.id = auth.uid() and p.is_admin));
create policy "og admin edits" on og_sightings for update to authenticated using (exists (select 1 from og_profiles p where p.id = auth.uid() and p.is_admin));
create policy "og anyone queues" on og_ingest_queue for insert to anon, authenticated with check (status = 'new');
create policy "og admin queue" on og_ingest_queue for all to authenticated using (exists (select 1 from og_profiles p where p.id = auth.uid() and p.is_admin));
create policy "og claim insert" on og_claims for insert to authenticated with check (claimant_id = auth.uid());
create policy "og claim read" on og_claims for select to authenticated using (claimant_id = auth.uid() or exists (select 1 from og_sightings s where s.id = sighting_id and s.owner_id = auth.uid()));
create policy "og msg read" on og_claim_messages for select to authenticated using (exists (select 1 from og_claims c join og_sightings s on s.id = c.sighting_id where c.id = claim_id and (c.claimant_id = auth.uid() or s.owner_id = auth.uid())));
create policy "og msg write" on og_claim_messages for insert to authenticated with check (sender_id = auth.uid() and exists (select 1 from og_claims c join og_sightings s on s.id = c.sighting_id where c.id = claim_id and (c.claimant_id = auth.uid() or s.owner_id = auth.uid())));
create policy "og sponsors public" on og_sponsors for select using (true);
create policy "og regions public" on og_regions for select using (true);
create policy "og products public" on og_products for select using (true);

insert into storage.buckets (id, name, public) values ('og-photos', 'og-photos', true) on conflict (id) do nothing;
create policy "og photos read" on storage.objects for select using (bucket_id = 'og-photos');
create policy "og photos upload" on storage.objects for insert to anon, authenticated with check (bucket_id = 'og-photos');
