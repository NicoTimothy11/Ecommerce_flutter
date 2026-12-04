-- Profiles. id = auth.users.id for real users.
-- No FK to auth.users on purpose: seeded fake Sellers have no auth account.
create table public.profiles (
  id           uuid primary key,
  display_name text not null default 'New user' check (char_length(display_name) between 1 and 50),
  avatar_url   text,
  role         text not null default 'customer' check (role in ('customer','admin')),
  is_banned    boolean not null default false,
  created_at   timestamptz not null default now()
);

create table public.listings (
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
create index listings_active_newest on public.listings (created_at desc) where status = 'active';
create index listings_seller on public.listings (seller_id);

create table public.addresses (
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
create unique index addresses_one_default on public.addresses (user_id) where is_default;

create table public.orders (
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
create index orders_buyer on public.orders (buyer_id, created_at desc);

create table public.order_items (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.orders(id) on delete cascade,
  listing_id uuid not null references public.listings(id),
  seller_id  uuid not null references public.profiles(id),
  title      text not null,
  price      numeric(10,2) not null,
  image_url  text
);
-- A Listing can be sold only once (backs up the checkout lock).
create unique index order_items_listing_once on public.order_items (listing_id);
create index order_items_seller on public.order_items (seller_id);

create table public.reviews (
  id            uuid primary key default gen_random_uuid(),
  seller_id     uuid not null references public.profiles(id),
  reviewer_id   uuid not null default auth.uid() references public.profiles(id),
  order_item_id uuid unique references public.order_items(id),   -- null only for seeded Reviews
  rating        int  not null check (rating between 1 and 5),
  comment       text not null default '' check (char_length(comment) <= 500),
  created_at    timestamptz not null default now()
);
create index reviews_seller on public.reviews (seller_id, created_at desc);

create view public.seller_ratings with (security_invoker = true) as
  select seller_id,
         round(avg(rating)::numeric, 1) as average,
         count(*)::int                  as review_count
  from public.reviews
  group by seller_id;
