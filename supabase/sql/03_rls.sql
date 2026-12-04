-- Safe to re-run: RLS is (re-)enabled, every policy is dropped then recreated.
alter table public.profiles    enable row level security;
alter table public.listings    enable row level security;
alter table public.addresses   enable row level security;
alter table public.orders      enable row level security;
alter table public.order_items enable row level security;
alter table public.reviews     enable row level security;

-- PROFILES: everyone signed in can read. You can update only your own display_name.
drop policy if exists "profiles: read" on public.profiles;
create policy "profiles: read" on public.profiles
  for select to authenticated using (true);
drop policy if exists "profiles: update own" on public.profiles;
create policy "profiles: update own" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- GRANTS. New Supabase projects do NOT auto-grant API roles access to public tables;
-- without these every request fails with 42501 "permission denied" before RLS is even
-- consulted. Start from nothing, then grant only what the app needs (RLS narrows it further).
grant usage on schema public to anon, authenticated;
revoke all on all tables in schema public from anon, authenticated;

grant select on public.profiles, public.listings, public.orders,
                public.order_items, public.reviews, public.seller_ratings to authenticated;
grant insert, update on public.listings to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;
grant insert on public.reviews to authenticated;
-- Column-level lock: role and is_banned can never be changed from the app.
grant update (display_name) on public.profiles to authenticated;

-- LISTINGS
drop policy if exists "listings: read" on public.listings;
create policy "listings: read" on public.listings
  for select to authenticated using (true);
drop policy if exists "listings: create own" on public.listings;
create policy "listings: create own" on public.listings
  for insert to authenticated
  with check (seller_id = auth.uid() and status = 'active' and not public.is_banned());
drop policy if exists "listings: seller removes own active" on public.listings;
create policy "listings: seller removes own active" on public.listings
  for update to authenticated
  using (seller_id = auth.uid() and status in ('active','removed'))
  with check (seller_id = auth.uid() and status in ('active','removed'));
drop policy if exists "listings: admin updates any" on public.listings;
create policy "listings: admin updates any" on public.listings
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());
-- No delete policy: Listings are never deleted, only Removed.

-- ADDRESSES: only your own.
drop policy if exists "addresses: own" on public.addresses;
create policy "addresses: own" on public.addresses
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ORDERS: read your own (or all, if Admin). No insert policy: only checkout() can create.
drop policy if exists "orders: read own or admin" on public.orders;
create policy "orders: read own or admin" on public.orders
  for select to authenticated using (buyer_id = auth.uid() or public.is_admin());

-- ORDER ITEMS: the Buyer, the Seller of that item, or an Admin.
drop policy if exists "order_items: read" on public.order_items;
create policy "order_items: read" on public.order_items
  for select to authenticated using (
    seller_id = auth.uid()
    or public.is_admin()
    or exists (select 1 from public.orders o where o.id = order_items.order_id and o.buyer_id = auth.uid())
  );

-- REVIEWS: everyone reads. Create only for your own Order Item, about that item's Seller, once.
drop policy if exists "reviews: read" on public.reviews;
create policy "reviews: read" on public.reviews
  for select to authenticated using (true);
drop policy if exists "reviews: create for own order item" on public.reviews;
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

