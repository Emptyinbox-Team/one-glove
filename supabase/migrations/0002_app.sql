-- One Glove: app-facing additions. Requires 0001_init.sql.

-- 1. Plain lat/lng so the iOS client never has to speak WKT; a trigger derives the geographies.
alter table posts
  add column if not exists lat double precision,
  add column if not exists lng double precision;
alter table posts alter column location drop not null;
alter table posts alter column location_fuzzed drop not null;

create or replace function posts_fill_geo() returns trigger language plpgsql as $$
begin
  if new.lat is not null and new.lng is not null then
    new.location := st_setsrid(st_makepoint(new.lng, new.lat), 4326)::geography;
    -- ponytail: 3-decimal rounding ≈ 100 m; good enough for "fuzzed to ~200 m"
    new.location_fuzzed := st_setsrid(st_makepoint(round(new.lng::numeric,3), round(new.lat::numeric,3)), 4326)::geography;
  end if;
  if new.case_number is null then
    new.case_number := (case when new.kind = 'lost' then 'OG-' else 'WR-' end)
      || to_char(now(), 'YYYY') || '-' || lpad(nextval('case_seq')::text, 5, '0');
  end if;
  return new;
end $$;
create sequence if not exists case_seq start 1000;
drop trigger if exists posts_fill_geo_t on posts;
create trigger posts_fill_geo_t before insert or update of lat, lng on posts
  for each row execute function posts_fill_geo();
alter table posts alter column case_number drop not null;
update posts set lat = st_y(location::geometry), lng = st_x(location::geometry) where lat is null;

-- 2. Profiles follow auth.users.
create or replace function handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, handle) values (new.id, 'detective_' || left(replace(new.id::text,'-',''), 6))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

-- 3. Public Wall view: fuzzed location only, no device ids.
create or replace view wall as
  select id, case_number, kind, status, hand, type, colours, material, is_child, photo_path,
         round(st_y(location_fuzzed::geometry)::numeric, 3) as lat,
         round(st_x(location_fuzzed::geometry)::numeric, 3) as lng,
         place, city, seen_at, radius_m, note, owner_id, created_at
  from posts where status in ('open','matched');
grant select on wall to anon, authenticated;

-- 4. RLS.
alter table profiles enable row level security;
alter table posts enable row level security;
alter table matches enable row level security;
alter table messages enable row level security;
alter table reunions enable row level security;

create policy "profiles readable" on profiles for select using (true);
create policy "own profile" on profiles for update using (auth.uid() = id);

-- Anyone (even anonymous finders) may post; the Wall view is how the public reads.
create policy "anyone posts" on posts for insert to anon, authenticated with check (true);
create policy "participants read exact post" on posts for select to authenticated
  using (owner_id = auth.uid() or exists (
    select 1 from matches m where (m.lost_post_id = posts.id or m.found_post_id = posts.id)
      and exists (select 1 from posts p2 where p2.id in (m.lost_post_id, m.found_post_id) and p2.owner_id = auth.uid())));
create policy "owner edits post" on posts for update to authenticated using (owner_id = auth.uid());

create policy "participants read matches" on matches for select to authenticated
  using (exists (select 1 from posts p where p.id in (lost_post_id, found_post_id) and p.owner_id = auth.uid()));
create policy "participants confirm" on matches for update to authenticated
  using (exists (select 1 from posts p where p.id in (lost_post_id, found_post_id) and p.owner_id = auth.uid()));

create policy "participants read messages" on messages for select to authenticated
  using (exists (select 1 from matches m join posts p on p.id in (m.lost_post_id, m.found_post_id)
                 where m.id = messages.match_id and p.owner_id = auth.uid()));
create policy "participants write messages" on messages for insert to authenticated
  with check (sender_id = auth.uid() and exists (select 1 from matches m join posts p on p.id in (m.lost_post_id, m.found_post_id)
                 where m.id = messages.match_id and p.owner_id = auth.uid()));
create policy "reunions readable" on reunions for select using (true);

-- 5. Storage bucket for photos (public read, anyone may upload under photos/).
insert into storage.buckets (id, name, public) values ('photos', 'photos', true) on conflict (id) do nothing;
create policy "photos public read" on storage.objects for select using (bucket_id = 'photos');
create policy "photos upload" on storage.objects for insert to anon, authenticated with check (bucket_id = 'photos');

-- 6. Matching. Called by the app right after a post is created.
--    score = 0.45 sim + 0.20 geo + 0.15 time + 0.20 attr ; hand mismatch => 0 (filtered out)
create or replace function find_matches(p_post_id uuid) returns setof matches
language plpgsql security definer set search_path = public as $$
declare src posts%rowtype;
begin
  select * into src from posts where id = p_post_id;
  if src.id is null then return; end if;

  insert into matches (lost_post_id, found_post_id, score)
  select case when src.kind = 'lost' then src.id else c.id end,
         case when src.kind = 'lost' then c.id else src.id end,
         round((
           0.45 * coalesce(case when src.embedding is not null and c.embedding is not null
                               then 1 - (src.embedding <=> c.embedding) end, 0.5)
         + 0.20 * greatest(0, 1 - st_distance(src.location, c.location) / greatest(coalesce(src.radius_m, c.radius_m, 5000), 1))
         + 0.15 * greatest(0, 1 - abs(extract(epoch from (src.seen_at - c.seen_at))) / (60*86400))
         + 0.20 * ((case when src.type = c.type then 0.4 else 0 end)
                 + (case when src.colours && c.colours then 0.4 else 0 end)
                 + (case when src.is_child = c.is_child then 0.2 else 0 end))
         )::numeric, 3) as score
  from posts c
  where c.id <> src.id
    and c.kind <> src.kind
    and c.status = 'open'
    and (src.hand is null or c.hand is null or src.hand = c.hand)
    and st_dwithin(src.location, c.location, greatest(coalesce(src.radius_m, c.radius_m, 5000), 1) * 2)
    and abs(extract(epoch from (src.seen_at - c.seen_at))) < 60*86400
  order by score desc
  limit 5
  on conflict (lost_post_id, found_post_id) do nothing;

  return query select * from matches where lost_post_id = p_post_id or found_post_id = p_post_id order by score desc;
end $$;
grant execute on function find_matches(uuid) to anon, authenticated;

-- 7. Confirm a match from one side; both sides confirmed => posts matched; reunion row created on mark_reunited.
create or replace function confirm_match(p_match_id uuid, p_yes boolean) returns matches
language plpgsql security definer set search_path = public as $$
declare m matches%rowtype; is_lost boolean;
begin
  select * into m from matches where id = p_match_id;
  select (owner_id = auth.uid()) into is_lost from posts where id = m.lost_post_id;
  if not p_yes then
    update matches set rejected_by = auth.uid() where id = p_match_id returning * into m; return m;
  end if;
  if is_lost then update matches set lost_confirmed = true where id = p_match_id returning * into m;
  else update matches set found_confirmed = true where id = p_match_id returning * into m; end if;
  if m.lost_confirmed and m.found_confirmed then
    update posts set status = 'matched' where id in (m.lost_post_id, m.found_post_id);
  end if;
  return m;
end $$;
grant execute on function confirm_match(uuid, boolean) to authenticated;

create or replace function mark_reunited(p_match_id uuid) returns reunions
language plpgsql security definer set search_path = public as $$
declare m matches%rowtype; l posts%rowtype; f posts%rowtype; r reunions%rowtype;
begin
  select * into m from matches where id = p_match_id;
  select * into l from posts where id = m.lost_post_id;
  select * into f from posts where id = m.found_post_id;
  insert into reunions (match_id, days_apart, distance_m)
  values (p_match_id, greatest(0, extract(day from now() - l.seen_at))::int, st_distance(l.location, f.location)::int)
  on conflict (match_id) do update set reunited_at = now() returning * into r;
  update posts set status = 'reunited' where id in (l.id, f.id);
  update profiles set reunions_count = reunions_count + 1,
    rank = case when reunions_count + 1 >= 25 then 'Commissioner' when reunions_count + 1 >= 5 then 'Inspector' else 'Constable' end
  where id = f.owner_id;
  return r;
end $$;
grant execute on function mark_reunited(uuid) to authenticated;
