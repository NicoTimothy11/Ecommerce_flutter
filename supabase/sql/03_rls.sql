-- PROFILES: everyone signed in can read. You can update only your own display_name.
create policy "profiles: read" on public.profiles
  for select to authenticated using (true);
create policy "profiles: update own" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Column-level lock: role and is_banned can never be changed from the app.
revoke insert, update, delete on public.profiles from anon, authenticated;
grant update (display_name) on public.profiles to authenticated;

-- LISTINGS
create policy "listings: read" on public.listings
  for select to authenticated using (true);
create policy "listings: create own" on public.listings
  for insert to authenticated
  with check (seller_id = auth.uid() and status = 'active' and not public.is_banned());
create policy "listings: seller removes own active" on public.listings
  for update to authenticated
  using (seller_id = auth.uid() and status in ('active','removed'))
  with check (seller_id = auth.uid() and status in ('active','removed'));
create policy "listings: admin updates any" on public.listings
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- No delete policy: Listings are never deleted, only Removed.

-- ADDRESSES: only your own.
create policy "addresses: own" on public.addresses
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ORDERS: read your own (or all, if Admin). No insert policy: only checkout() can create.
create policy "orders: read own or admin" on public.orders
  for select to authenticated using (buyer_id = auth.uid() or public.is_admin());

-- ORDER ITEMS: the Buyer, the Seller of that item, or an Admin.
create policy "order_items: read" on public.order_items
  for select to authenticated using (
    seller_id = auth.uid()
    or public.is_admin()
    or exists (select 1 from public.orders o where o.id = order_items.order_id and o.buyer_id = auth.uid())
  );

-- REVIEWS: everyone reads. Create only for your own Order Item, about that item's Seller, once.
create policy "reviews: read" on public.reviews
  for select to authenticated using (true);
create policy "reviews: create for own order item" on public.reviews
  for insert to authenticated with check (
    reviewer_id = auth.uid()
    and reviews.order_item_id is not null
    and exists (
      select 1 from public.order_items oi
      join public.orders o on o.id = oi.order_id
      where oi.id = reviews.order_item_id
        and o.buyer_id = auth.uid()
        and oi.seller_id = reviews.seller_id
    )
  );
