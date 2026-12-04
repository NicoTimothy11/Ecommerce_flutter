-- ALL-IN-ONE: paste into Supabase SQL editor. Idempotent; safe over a partial earlier run.

-- ======== 01_schema ========
-- Safe to re-run: every statement is IF NOT EXISTS / OR REPLACE.
-- Profiles. id = auth.users.id for real users.
-- No FK to auth.users on purpose: seeded fake Sellers have no auth account.
create table if not exists public.profiles (
  id           uuid primary key,
  display_name text not null default 'New user' check (char_length(display_name) between 1 and 50),
  avatar_url   text,
  role         text not null default 'customer' check (role in ('customer','admin')),
  is_banned    boolean not null default false,
  created_at   timestamptz not null default now()
);

create table if not exists public.listings (
  id          uuid primary key default gen_random_uuid(),
  seller_id   uuid not null default auth.uid() references public.profiles(id),
  title       text not null check (char_length(title) between 3 and 80),
  description text not null default '' check (char_length(description) <= 2000),
  price       numeric(10,2) not null check (price > 0 and price <= 1000000),
  category    text not null check (category in ('electronics','clothing','furniture','books','sports','other')),
  condition   text not null check (condition in ('like_new','good','fair')),
  image_url   text,
  status      text not null default 'active' check (status in ('active','sold','removed')),
  created_at  timestamptz not null default now()
);
create index if not exists listings_active_newest on public.listings (created_at desc) where status = 'active';
create index if not exists listings_seller on public.listings (seller_id);

create table if not exists public.addresses (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  label          text not null default 'Home',
  recipient_name text not null,
  phone          text not null,
  street         text not null,
  city           text not null,
  postal_code    text not null,
  is_default     boolean not null default false,
  created_at     timestamptz not null default now()
);
-- At most one default Address per user.
create unique index if not exists addresses_one_default on public.addresses (user_id) where is_default;

create table if not exists public.orders (
  id                  uuid primary key default gen_random_uuid(),
  buyer_id            uuid not null references public.profiles(id),
  status              text not null default 'paid' check (status in ('paid')),
  total               numeric(12,2) not null,
  card_brand          text not null,
  card_last4          text not null check (card_last4 ~ '^[0-9]{4}$'),
  ship_recipient_name text not null,
  ship_phone          text not null,
  ship_street         text not null,
  ship_city           text not null,
  ship_postal_code    text not null,
  created_at          timestamptz not null default now()
);
create index if not exists orders_buyer on public.orders (buyer_id, created_at desc);

create table if not exists public.order_items (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.orders(id) on delete cascade,
  listing_id uuid not null references public.listings(id),
  seller_id  uuid not null references public.profiles(id),
  title      text not null,
  price      numeric(10,2) not null,
  image_url  text
);
-- A Listing can be sold only once (backs up the checkout lock).
create unique index if not exists order_items_listing_once on public.order_items (listing_id);
create index if not exists order_items_seller on public.order_items (seller_id);

create table if not exists public.reviews (
  id            uuid primary key default gen_random_uuid(),
  seller_id     uuid not null references public.profiles(id),
  reviewer_id   uuid not null default auth.uid() references public.profiles(id),
  order_item_id uuid unique references public.order_items(id),   -- null only for seeded Reviews
  rating        int  not null check (rating between 1 and 5),
  comment       text not null default '' check (char_length(comment) <= 500),
  created_at    timestamptz not null default now()
);
create index if not exists reviews_seller on public.reviews (seller_id, created_at desc);

create or replace view public.seller_ratings with (security_invoker = true) as
  select seller_id,
         round(avg(rating)::numeric, 1) as average,
         count(*)::int                  as review_count
  from public.reviews
  group by seller_id;

-- ======== 02_functions ========
-- Safe to re-run.
-- Every new auth user (email/password or Google) gets a Profile: this is the "sign-up".
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    left(coalesce(nullif(new.raw_user_meta_data->>'full_name', ''), nullif(new.raw_user_meta_data->>'name', ''),
                  nullif(split_part(new.email, '@', 1), ''), 'New user'), 50),
    coalesce(new.raw_user_meta_data->>'avatar_url', new.raw_user_meta_data->>'picture')
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Repair: users who signed up while the trigger was missing/broken have no Profile,
-- and the app cannot load them. Create the missing ones.
insert into public.profiles (id, display_name, avatar_url)
select u.id,
       left(coalesce(nullif(u.raw_user_meta_data->>'full_name', ''), nullif(u.raw_user_meta_data->>'name', ''),
                     nullif(split_part(u.email, '@', 1), ''), 'New user'), 50),
       coalesce(u.raw_user_meta_data->>'avatar_url', u.raw_user_meta_data->>'picture')
from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id);

-- security definer so policies can call these without RLS recursion on profiles.
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_banned() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and is_banned);
$$;

-- ======== 03_rls ========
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


-- ======== 04_rpc ========
-- Safe to re-run.
-- See ADR-0002. All or nothing; raises 'unavailable' if any item can't be bought.
create or replace function public.checkout(
  p_listing_ids uuid[],
  p_address_id  uuid,
  p_card_brand  text,
  p_card_last4  text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_buyer uuid := auth.uid();
  v_ids   uuid[];
  v_addr  public.addresses%rowtype;
  v_ok    int;
  v_total numeric(12,2);
  v_order uuid;
begin
  if v_buyer is null then raise exception 'not_authenticated'; end if;
  if public.is_banned() then raise exception 'banned'; end if;

  select array_agg(distinct x) into v_ids from unnest(p_listing_ids) as x;
  if v_ids is null then raise exception 'empty_cart'; end if;
  if p_card_last4 is null or p_card_last4 !~ '^[0-9]{4}$' then raise exception 'invalid_card'; end if;

  select * into v_addr from public.addresses where id = p_address_id and user_id = v_buyer;
  if not found then raise exception 'invalid_address'; end if;

  -- Lock the rows: a second concurrent checkout waits here, then sees status = 'sold'.
  perform 1 from public.listings where id = any(v_ids) for update;

  select count(*), coalesce(sum(price), 0) into v_ok, v_total
  from public.listings
  where id = any(v_ids) and status = 'active' and seller_id <> v_buyer;
  if v_ok <> cardinality(v_ids) then raise exception 'unavailable'; end if;

  insert into public.orders (buyer_id, total, card_brand, card_last4,
    ship_recipient_name, ship_phone, ship_street, ship_city, ship_postal_code)
  values (v_buyer, v_total, coalesce(nullif(p_card_brand, ''), 'Card'), p_card_last4,
    v_addr.recipient_name, v_addr.phone, v_addr.street, v_addr.city, v_addr.postal_code)
  returning id into v_order;

  insert into public.order_items (order_id, listing_id, seller_id, title, price, image_url)
  select v_order, id, seller_id, title, price, image_url
  from public.listings where id = any(v_ids);

  update public.listings set status = 'sold' where id = any(v_ids);
  return v_order;
end $$;

create or replace function public.admin_set_banned(p_user_id uuid, p_banned boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  update public.profiles set is_banned = p_banned where id = p_user_id and role <> 'admin';
end $$;

revoke execute on function public.checkout(uuid[], uuid, text, text) from public, anon;
revoke execute on function public.admin_set_banned(uuid, boolean)     from public, anon;
grant  execute on function public.checkout(uuid[], uuid, text, text) to authenticated;
grant  execute on function public.admin_set_banned(uuid, boolean)     to authenticated;

-- ======== 05_storage ========
-- Safe to re-run. Storage for Listing photos (public bucket: anyone can read the URL).
insert into storage.buckets (id, name, public)
values ('listing-images', 'listing-images', true)
on conflict (id) do update set public = true;

-- Upload only into a folder named after your own user id: <uid>/<file>.jpg
drop policy if exists "listing-images: upload own folder" on storage.objects;
create policy "listing-images: upload own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'listing-images' and (storage.foldername(name))[1] = auth.uid()::text);

-- ======== 06_seed ========
-- Safe to re-run: fixed ids + ON CONFLICT DO NOTHING (run after 01-05).
-- Seed data (run after SQL 01-05)
insert into public.profiles (id, display_name, avatar_url) values
  ('00000000-0000-0000-0000-000000000001', 'Alex Rivera', 'https://ui-avatars.com/api/?format=png&name=Alex+Rivera'),
  ('00000000-0000-0000-0000-000000000002', 'Jamie Cruz',  'https://ui-avatars.com/api/?format=png&name=Jamie+Cruz'),
  ('00000000-0000-0000-0000-000000000003', 'Sam Lee',     'https://ui-avatars.com/api/?format=png&name=Sam+Lee'),
  ('00000000-0000-0000-0000-000000000004', 'Pat Garcia',  'https://ui-avatars.com/api/?format=png&name=Pat+Garcia'),
  ('00000000-0000-0000-0000-000000000005', 'Robin Tan',   'https://ui-avatars.com/api/?format=png&name=Robin+Tan')
on conflict (id) do nothing;

-- Clean up copies left by earlier seed runs (random ids), only for the fake sellers
-- and only rows nobody has bought / reviewed through the app.
delete from public.listings l
where l.seller_id::text like '00000000-0000-0000-0000-00000000000_'
  and l.id::text not like '10000000-%'
  and not exists (select 1 from public.order_items oi where oi.listing_id = l.id);
delete from public.reviews r
where r.order_item_id is null
  and r.reviewer_id::text like '00000000-0000-0000-0000-00000000000_'
  and r.id::text not like '20000000-%';

insert into public.listings (id, seller_id, title, description, price, category, condition, image_url, created_at)
select ('10000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid,
       ('00000000-0000-0000-0000-00000000000' || s)::uuid, t, d, p, c, cond,
       'https://placehold.co/600x600/png?text=' || replace(t, ' ', '+'),
       now() - make_interval(hours => n)
from (values
  ( 1, 1, 'iPhone 12 64GB',              'Battery health 85%. Small scratch on the back, screen perfect.', 320, 'electronics', 'good'),
  ( 2, 2, 'Noise Cancelling Headphones', 'Works great, comes with the case and cable.',                   150, 'electronics', 'like_new'),
  ( 3, 3, 'Dell 24-inch Monitor',        '1080p IPS. One dead pixel near the corner.',                    70,  'electronics', 'fair'),
  ( 4, 4, 'Denim Jacket (M)',            'Worn a few times, no stains.',                                  25,  'clothing',    'like_new'),
  ( 5, 5, 'Running Shoes Size 42',       'Used for one season, soles still good.',                        30,  'clothing',    'good'),
  ( 6, 1, 'Winter Coat (L)',             'Warm. Zipper replaced last year.',                              45,  'clothing',    'fair'),
  ( 7, 2, 'Wooden Desk Lamp',            'Warm light, bulb included.',                                    18,  'furniture',   'good'),
  ( 8, 3, 'White Bookshelf',             'Five shelves. Pick-up only.',                                   40,  'furniture',   'good'),
  ( 9, 4, 'Office Chair',                'Adjustable height, armrest slightly worn.',                     55,  'furniture',   'fair'),
  (10, 5, 'Floor Lamp',                  'Tall black lamp, dimmable.',                                    22,  'furniture',   'like_new'),
  (11, 1, 'Clean Code Paperback',        'Some highlights in chapter 2.',                                 12,  'books',       'good'),
  (12, 2, 'Algorithms Textbook',         'Hardcover, 3rd edition.',                                       35,  'books',       'good'),
  (13, 3, 'Set of 5 Mystery Novels',     'Paperbacks, each read once.',                                   15,  'books',       'like_new'),
  (14, 4, 'Mountain Bike',               '21 speeds, new brake pads.',                                    180, 'sports',      'good'),
  (15, 5, 'Yoga Mat',                    'Purple, 6mm, washed.',                                          10,  'sports',      'like_new'),
  (16, 1, 'Basketball',                  'Indoor/outdoor, holds air well.',                               8,   'sports',      'fair'),
  (17, 2, 'Acoustic Guitar',             'With strap and spare strings.',                                 90,  'other',       'good'),
  (18, 3, 'Board Game Bundle',           'Three games, all pieces included.',                             28,  'other',       'good')
) as v(n, s, t, d, p, c, cond)
on conflict (id) do nothing;

-- Fake Reviews (no order_item_id). Reviewer is another fake Seller.
insert into public.reviews (id, seller_id, reviewer_id, rating, comment, created_at)
select ('20000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid,
       ('00000000-0000-0000-0000-00000000000' || s)::uuid,
       ('00000000-0000-0000-0000-00000000000' || r)::uuid,
       rating, comment, now() - make_interval(days => n)
from (values
  ( 1, 1, 2, 5, 'Item exactly as described. Fast replies.'),
  ( 2, 1, 3, 4, 'Good condition, slightly late meet-up.'),
  ( 3, 1, 4, 5, 'Would buy again!'),
  ( 4, 2, 1, 5, 'Super friendly seller.'),
  ( 5, 2, 5, 4, 'Headphones were like new.'),
  ( 6, 2, 3, 5, 'Smooth transaction.'),
  ( 7, 3, 1, 3, 'Monitor had more scratches than shown.'),
  ( 8, 3, 2, 4, 'OK overall.'),
  ( 9, 3, 5, 4, 'Well packed.'),
  (10, 4, 1, 5, 'Jacket fits perfectly.'),
  (11, 4, 3, 2, 'Chair was more worn than described.'),
  (12, 4, 5, 4, 'Bike rides great.'),
  (13, 5, 2, 5, 'Great seller, quick to respond.'),
  (14, 5, 4, 5, 'Shoes still have plenty of life.'),
  (15, 5, 1, 4, 'Nice lamp.')
) as v(n, s, r, rating, comment)
on conflict (id) do nothing;
