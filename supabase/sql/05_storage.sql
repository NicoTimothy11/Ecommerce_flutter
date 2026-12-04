-- Storage for Listing photos
create bucket listing-images with public = true;

-- Upload only into a folder named after your own user id: <uid>/<file>.jpg
create policy "listing-images: upload own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'listing-images' and (storage.foldername(name))[1] = auth.uid()::text);