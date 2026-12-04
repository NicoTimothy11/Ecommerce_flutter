-- Safe to re-run. Storage for Listing photos (public bucket: anyone can read the URL).
insert into storage.buckets (id, name, public)
values ('listing-images', 'listing-images', true)
on conflict (id) do update set public = true;

-- Upload only into a folder named after your own user id: <uid>/<file>.jpg
drop policy if exists "listing-images: upload own folder" on storage.objects;
create policy "listing-images: upload own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'listing-images' and (storage.foldername(name))[1] = auth.uid()::text);
