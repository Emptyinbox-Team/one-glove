-- A poster can take down their own post: matched by the install's device id (no account needed) or by owner.
-- ponytail: archives rather than deletes, so likes/claims stay consistent; the photo stays in storage (not public via the wall).
create or replace function og_delete_own(p_id uuid, p_device text) returns boolean
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update og_sightings set status = 'archived'
   where id = p_id and status <> 'archived'
     and (device_id = p_device or (auth.uid() is not null and owner_id = auth.uid()));
  get diagnostics n = row_count;
  return n > 0;
end $$;
grant execute on function og_delete_own(uuid, text) to anon, authenticated;
