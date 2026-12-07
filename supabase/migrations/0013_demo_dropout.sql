-- Demo gloves bow out as real ones arrive: every real sighting that is posted removes one demo glove.
-- Oldest demo first; the demo glove of the day goes last. Once the demo rows are gone this does nothing.
create or replace function og_drop_one_demo() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from og_sightings where id = (
    select id from og_sightings where photo_path like 'demo/%'
    order by (is_glove_of_day is not null), created_at limit 1);
  return new;
end $$;
drop trigger if exists og_drop_demo_on_real on og_sightings;
create trigger og_drop_demo_on_real after insert on og_sightings
  for each row when (new.photo_path not like 'demo/%') execute function og_drop_one_demo();
