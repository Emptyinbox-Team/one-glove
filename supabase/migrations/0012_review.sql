-- App Store / Play review requirements: in-app account deletion and blocking a poster.

-- 1. og_wall gains `poster`: an anonymous hash of who posted, so a reader can hide everything from one poster
--    without the wall ever exposing an account or device id. New column goes last; existing clients ignore it.
drop view if exists og_wall;
create view og_wall as
  select id, kind, photo_path, caption, glove_type, colours, lat_fuzzed as lat, lng_fuzzed as lng, place, city, country,
         found_at, status, source, instagram_url, instagram_handle, likes_count, is_glove_of_day, reward, created_at,
         md5(coalesce(owner_id::text, device_id, id::text)) as poster
  from og_sightings where status in ('live','claimed','reunited');
grant select on og_wall to anon, authenticated;

-- 2. A signed-in user deletes their own account. Their claims and messages go; gloves they posted stay, unlinked.
create or replace function og_delete_account() returns void
language plpgsql security definer set search_path = public as $$
declare u uuid := auth.uid();
begin
  if u is null then raise exception 'not signed in'; end if;
  delete from og_claim_messages where sender_id = u;
  delete from og_claims where claimant_id = u;            -- cascades the messages on those claims
  update og_sightings set owner_id = null where owner_id = u;
  delete from og_likes where liker = u::text;
  delete from og_reports where reporter = u::text;
  delete from auth.users where id = u;                    -- cascades og_profiles
end $$;
revoke execute on function og_delete_account() from public, anon;
grant execute on function og_delete_account() to authenticated;
