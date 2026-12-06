-- APB (All Points Bulletin): a lost-glove post lives in the same table as found sightings, kind = 'lost'.
alter table og_sightings add column if not exists kind text not null default 'found' check (kind in ('found','lost'));
alter table og_sightings add column if not exists reward text;
create index if not exists og_sightings_kind on og_sightings (kind, status);

drop view if exists og_wall;
create view og_wall as
  select id, kind, photo_path, caption, glove_type, colours, lat_fuzzed as lat, lng_fuzzed as lng, place, city, country,
         found_at, status, source, instagram_url, instagram_handle, likes_count, is_glove_of_day, reward, created_at
  from og_sightings where status in ('live','claimed','reunited');
grant select on og_wall to anon, authenticated;

drop function if exists og_search(double precision,double precision,int,timestamptz,timestamptz,text);
create or replace function og_search(p_lat double precision, p_lng double precision, p_radius_m int, p_from timestamptz, p_to timestamptz, p_type text default null, p_kind text default 'found')
returns table (id uuid, kind text, photo_path text, caption text, glove_type text, colours text[], lat double precision, lng double precision,
               place text, city text, country text, found_at timestamptz, status text, likes_count int, reward text, distance_m int)
language sql stable security definer set search_path = public as $$
  select s.id, s.kind, s.photo_path, s.caption, s.glove_type, s.colours, s.lat_fuzzed, s.lng_fuzzed, s.place, s.city, s.country,
         s.found_at, s.status, s.likes_count, s.reward, st_distance(s.location, st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography)::int
  from og_sightings s
  where s.status in ('live','claimed')
    and (p_kind is null or s.kind = p_kind)
    and st_dwithin(s.location, st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography, p_radius_m)
    and s.found_at between p_from and p_to
    and (p_type is null or s.glove_type = p_type)
  order by 16 asc, s.found_at desc
  limit 200;
$$;
grant execute on function og_search(double precision,double precision,int,timestamptz,timestamptz,text,text) to anon, authenticated;

create or replace function og_stats() returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'sightings', (select count(*) from og_sightings where status <> 'hidden' and kind = 'found'),
    'apbs', (select count(*) from og_sightings where status in ('live','claimed') and kind = 'lost'),
    'countries', (select count(distinct country) from og_sightings where country is not null),
    'reunited', (select count(*) from og_sightings where status = 'reunited'),
    'by_country', (select coalesce(json_agg(json_build_object('country', country, 'n', n) order by n desc), '[]'::json)
                   from (select country, count(*) n from og_sightings where country is not null and status <> 'hidden' group by country limit 20) t));
$$;

-- cleanup of the end-to-end test row
delete from og_sightings where id='192c498c-e129-44fc-9e87-c95ad7b63e99';
