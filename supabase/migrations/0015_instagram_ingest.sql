-- Instagram ingest: webhook writes to og_ingest_queue, an admin pins and approves, the function replies with the link.
alter table og_ingest_queue add column if not exists ig_media_id text;
alter table og_ingest_queue add column if not exists ig_comment_id text;
alter table og_ingest_queue add column if not exists sighting_id uuid references og_sightings(id);
alter table og_ingest_queue add column if not exists replied_at timestamptz;
create unique index if not exists og_ingest_queue_url on og_ingest_queue (instagram_url) where instagram_url is not null;

-- Approve: admin pins the post on the map; it becomes a live sighting credited to the poster.
create or replace function og_approve_ingest(p_id uuid, p_lat double precision, p_lng double precision, p_place text, p_city text, p_country text, p_caption text default null, p_type text default 'glove')
returns uuid language plpgsql security definer set search_path = public as $$
declare q og_ingest_queue%rowtype; sid uuid;
begin
  if not exists (select 1 from og_profiles where id = auth.uid() and is_admin) then raise exception 'admin only'; end if;
  select * into q from og_ingest_queue where id = p_id and status = 'new' for update;
  if q.id is null then raise exception 'not in queue'; end if;
  if q.photo_path is null then raise exception 'no photo stored for this item'; end if;
  insert into og_sightings (photo_path, caption, glove_type, lat, lng, place, city, country, found_at, status, source, instagram_url, instagram_handle, device_id)
  values (q.photo_path, left(coalesce(p_caption, q.caption, ''), 220), coalesce(p_type, 'glove'), p_lat, p_lng, p_place, p_city, p_country,
          coalesce(q.posted_at, q.created_at), 'live', case when q.source = 'instagram' then 'instagram' else 'link' end, q.instagram_url, q.handle, 'ingest')
  returning id into sid;
  update og_ingest_queue set status = 'approved', sighting_id = sid, lat = p_lat, lng = p_lng where id = p_id;
  return sid;
end $$;
grant execute on function og_approve_ingest(uuid, double precision, double precision, text, text, text, text, text) to authenticated;

create or replace function og_reject_ingest(p_id uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from og_profiles where id = auth.uid() and is_admin) then raise exception 'admin only'; end if;
  update og_ingest_queue set status = 'rejected' where id = p_id;
end $$;
grant execute on function og_reject_ingest(uuid) to authenticated;
