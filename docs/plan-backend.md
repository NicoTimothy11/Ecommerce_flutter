# Backend plan — Supabase + Dart data layer

You own: the Supabase project, Google OAuth, the SQL (schema, RLS, RPCs, Storage, seed), and everything in `lib/data/supabase/`, `lib/data/local/` and `lib/core/card.dart`.
Read first: [PRD](PRD.md), [contract](contract.md), [GLOSSARY](../GLOSSARY.md), [ADR-0001](adr/0001-rbac-enforced-by-rls.md), [ADR-0002](adr/0002-checkout-as-single-rpc.md).

Rule: the Frontend person works against fakes until you hand off. **Never change a model or an interface in `contract.md` without telling them.**

## Timeline
| Slot | Task | Section |
|---|---|---|
| Day 1, hour 0–1 | With FE: create the Flutter project and commit the contract code | §0 |
| Day 1, hour 1–3 | Supabase project, Google OAuth, SQL 1–5 | §1–§6 |
| Day 1, hour 3–4 | Seed data, make the Admin, run the verification script | §7–§9 |
| Day 1, hour 4–6 | Flutter config, models, AuthRepository, ListingRepository | §10–§13 |
| Day 1, hour 6–8 | SQLite, CartRepository, card helpers + test → **Handoff 1** | §12, §14, §15, §19 |
| Day 2, hour 0–3 | Address, Order, Review and Admin repositories | §16–§18 |
| Day 2, hour 3 | **Handoff 2**: FE switches to `FAKE=false` | §19 |
| Day 2, hour 3–8 | Run the PRD demo script with FE, fix bugs, build the APK | §20 |

---

## §0 Hour 1 together
- [ ] `flutter create --org com.team --project-name marketplace --platforms android .` (use your real team name instead of `com.team`; it also sets the deep link scheme in §1 and §10).
- [ ] `flutter pub add flutter_riverpod go_router supabase_flutter sqflite path image_picker`
- [ ] Create `lib/data/models.dart`, `repositories.dart`, `exceptions.dart` and `providers.dart`, copying them exactly from contract.md. The models only need fields and constructors for now.
- [ ] Add `env.json` to `.gitignore`. Commit `env.example.json`:
  ~~~json
  { "SUPABASE_URL": "https://YOUR-REF.supabase.co", "SUPABASE_ANON_KEY": "YOUR-ANON-OR-PUBLISHABLE-KEY" }
  ~~~
- [ ] Push to `main`. From now on, each of you works on your own branch and merges to `main` often (at least every few hours).

## §1 Supabase project and Google OAuth
- [ ] Create a project at supabase.com and save the database password somewhere safe.
- [ ] **Project Settings → API**: copy the Project URL and the anon (or publishable) key into your local `env.json`, then send it to FE privately.
- [ ] **Google Cloud Console** → create a new project → **APIs & Services → OAuth consent screen**: choose External, fill in app name and support email, and under **Test users** add both team members' Google accounts plus the Admin account. (While the app is in "Testing", only test users can sign in.)
- [ ] **APIs & Services → Credentials → Create credentials → OAuth client ID → Web application.** Under *Authorized redirect URIs*, add the **Callback URL** shown on Supabase's Google provider page. It looks like `https://YOUR-REF.supabase.co/auth/v1/callback`.
- [ ] **Supabase → Authentication → Sign In / Providers → Google**: turn it on, paste the Client ID and Client Secret, and save.
- [ ] **Supabase → Authentication → Sign In / Providers → Email**: turn it **off**, so Google is the only way in.
- [ ] **Supabase → Authentication → URL Configuration → Redirect URLs**: add `com.team.marketplace://login-callback`.

Run each SQL block below in **SQL Editor → New query**, in order. Also save each one into the repo as `supabase/sql/0N_name.sql`, so the setup can be rebuilt.

## §2 SQL 01 — schema
~~~sql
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
~~~

## §3 SQL 02 — Profile on sign-up and helper functions
~~~sql
-- Every new Google user gets a Profile (this is the "Sign-up").
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', split_part(new.email, '@', 1), 'New user'), 50),
    coalesce(new.raw_user_meta_data->>'avatar_url', new.raw_user_meta_data->>'picture')
  );
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- security definer so policies can call these without RLS recursion on profiles.
create function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create function public.is_banned() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and is_banned);
$$;
~~~

## §4 SQL 03 — Row Level Security (the RBAC)
~~~sql
alter table public.profiles    enable row level security;
alter table public.listings    enable row level security;
alter table public.addresses   enable row level security;
alter table public.orders      enable row level security;
alter table public.order_items enable row level security;
alter table public.reviews     enable row level security;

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
  using (seller_id = auth.uid() and status = 'active')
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
~~~

## §5 SQL 04 — RPCs (checkout, ban)
~~~sql
-- See ADR-0002. All or nothing; raises 'unavailable' if any item can't be bought.
create function public.checkout(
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

create function public.admin_set_banned(p_user_id uuid, p_banned boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  update public.profiles set is_banned = p_banned where id = p_user_id and role <> 'admin';
end $$;

revoke execute on function public.checkout(uuid[], uuid, text, text) from public, anon;
revoke execute on function public.admin_set_banned(uuid, boolean)     from public, anon;
grant  execute on function public.checkout(uuid[], uuid, text, text) to authenticated;
grant  execute on function public.admin_set_banned(uuid, boolean)     to authenticated;
~~~

## §6 SQL 05 — Storage for Listing photos
~~~sql
insert into storage.buckets (id, name, public)
values ('listing-images', 'listing-images', true);

-- Upload only into a folder named after your own user id: <uid>/<file>.jpg
create policy "listing-images: upload own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'listing-images' and (storage.foldername(name))[1] = auth.uid()::text);
-- Reading is public because the bucket is public (getPublicUrl).
~~~

## §7 SQL 06 — Seed (mock data)
~~~sql
insert into public.profiles (id, display_name, avatar_url) values
  ('00000000-0000-0000-0000-000000000001', 'Alex Rivera', 'https://ui-avatars.com/api/?format=png&name=Alex+Rivera'),
  ('00000000-0000-0000-0000-000000000002', 'Jamie Cruz',  'https://ui-avatars.com/api/?format=png&name=Jamie+Cruz'),
  ('00000000-0000-0000-0000-000000000003', 'Sam Lee',     'https://ui-avatars.com/api/?format=png&name=Sam+Lee'),
  ('00000000-0000-0000-0000-000000000004', 'Pat Garcia',  'https://ui-avatars.com/api/?format=png&name=Pat+Garcia'),
  ('00000000-0000-0000-0000-000000000005', 'Robin Tan',   'https://ui-avatars.com/api/?format=png&name=Robin+Tan')
on conflict (id) do nothing;

insert into public.listings (seller_id, title, description, price, category, condition, image_url, created_at)
select ('00000000-0000-0000-0000-00000000000' || s)::uuid, t, d, p, c, cond,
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
) as v(n, s, t, d, p, c, cond);

-- Fake Reviews (no order_item_id). Reviewer is another fake Seller.
insert into public.reviews (seller_id, reviewer_id, rating, comment, created_at)
select ('00000000-0000-0000-0000-00000000000' || s)::uuid,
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
) as v(n, s, r, rating, comment);
~~~
- [ ] Check: `select count(*) from listings` returns 18, and `select * from seller_ratings` returns 5 rows.

## §8 SQL 07 — Make the Admin
Sign in once in the app with the Admin's Google account first (that creates its Profile), then run:
~~~sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'ADMIN-EMAIL-HERE');
~~~

## §9 Verification script (run before Handoff 1)
Each block pretends to be a user, runs one test, and rolls everything back. **Run the blocks one at a time.** Write down the result next to each checkbox.
~~~sql
-- Wrap every test like this (change "sub" to the user you want to act as):
begin;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
set local role authenticated;
-- ... test statements ...
rollback;
~~~
- [ ] **V1 — Checkout works and blocks a double sale** (as user 2):
  ~~~sql
  insert into public.addresses (recipient_name, phone, street, city, postal_code, is_default)
  values ('Test', '0900', '1 Main St', 'City', '1000', true);
  select public.checkout(
    array[(select id from public.listings where seller_id = '00000000-0000-0000-0000-000000000001' and status = 'active' order by created_at limit 1)],
    (select id from public.addresses limit 1), 'Visa', '4242');          -- expect: a uuid
  select public.checkout(
    array[(select id from public.listings where seller_id = '00000000-0000-0000-0000-000000000001' and status = 'sold' limit 1)],
    (select id from public.addresses limit 1), 'Visa', '4242');          -- expect: ERROR unavailable
  ~~~
- [ ] **V2 — Can't buy your own Listing** (as user 2): insert an Address as in V1, then call `public.checkout` on one of user 2's own Listings → expect `ERROR unavailable`.
- [ ] **V3 — Can't make yourself Admin**: `update public.profiles set role = 'admin' where id = auth.uid();` → expect `ERROR permission denied`.
- [ ] **V4 — Can't create an Order directly**: `insert into public.orders (buyer_id, total, card_brand, card_last4, ship_recipient_name, ship_phone, ship_street, ship_city, ship_postal_code) values (auth.uid(), 1, 'Visa', '4242', 'a','b','c','d','e');` → expect `ERROR new row violates row-level security policy`.
- [ ] **V5 — Can't remove someone else's Listing**: `update public.listings set status = 'removed' where seller_id = '00000000-0000-0000-0000-000000000001';` → expect `UPDATE 0`.
- [ ] **V6 — Can't review without buying**: `insert into public.reviews (seller_id, rating, comment) values ('00000000-0000-0000-0000-000000000001', 1, 'x');` → expect an RLS error.
- [ ] **V7 — A Customer can't ban**: `select public.admin_set_banned('00000000-0000-0000-0000-000000000001', true);` → expect `ERROR forbidden`.
- [ ] **V8 — A Banned user can't list**: first, as `postgres` (no wrapper), run `update public.profiles set is_banned = true where id = '00000000-0000-0000-0000-000000000002';`. Then inside the wrapper: `insert into public.listings (title, price, category, condition) values ('Test item', 5, 'other', 'good');` → expect an RLS error. **Then set `is_banned = false` again.**
- [ ] **V9 — Admin sees all Orders**: after at least one real Checkout from the app, use the wrapper with the Admin's real user id and run `select count(*) from public.orders;` → expect every Order, not just the Admin's own.

## §10 Flutter platform setup
- [ ] `android/app/src/main/AndroidManifest.xml`: add the internet permission (release builds don't get it otherwise) and the deep link inside the main `<activity>`:
  ~~~xml
  <manifest ...>
    <uses-permission android:name="android.permission.INTERNET"/>
    <application ...>
      <activity android:name=".MainActivity" ...>
        <!-- existing intent-filter stays -->
        <intent-filter>
          <action android:name="android.intent.action.VIEW" />
          <category android:name="android.intent.category.DEFAULT" />
          <category android:name="android.intent.category.BROWSABLE" />
          <data android:scheme="com.team.marketplace" android:host="login-callback" />
        </intent-filter>
      </activity>
    </application>
  </manifest>
  ~~~
- [ ] `lib/main.dart` (FE owns the rest of the file):
  ~~~dart
  Future<void> main() async {
    WidgetsFlutterBinding.ensureInitialized();
    if (!useFakes) {
      await Supabase.initialize(
        url: const String.fromEnvironment('SUPABASE_URL'),
        anonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
      );
    }
    runApp(const ProviderScope(child: App()));
  }
  ~~~
- [ ] Smoke test: `flutter run --dart-define=FAKE=false --dart-define-from-file=env.json` starts without errors.

## §11 Models — `fromJson` / `toJson`
- [ ] Add `factory X.fromJson(Map<String, dynamic> j)` to every model. Rules:
  - Numbers: `(j['price'] as num).toDouble()`, because Postgres numeric can arrive as int.
  - Enums: `Category.values.byName(j['category'])`. Condition maps `'like_new'` ↔ `Condition.likeNew`.
  - Dates: `DateTime.parse(j['created_at'])`.
  - Listing's seller comes from the join: `(j['seller'] as Map?)?['display_name'] ?? 'Unknown'`.
  - OrderItem.reviewed: `final r = j['reviews']; reviewed = r is List ? r.isNotEmpty : r != null;` (PostgREST returns an object or a list depending on the unique FK, so handle both).
  - Review's reviewer comes from the join alias `reviewer`.
- [ ] Add `Listing.toJson()` that outputs **the same shape** `fromJson` reads (including `'seller': {'display_name': ..., 'avatar_url': ...}`), so the SQLite cache round-trips.

## §12 SQLite — `lib/data/local/db.dart`
~~~dart
class LocalDb {
  static Database? _db;
  static Future<Database> get() async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'marketplace.db'),
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''create table cart_items (
            listing_id text primary key, seller_id text not null, title text not null,
            price real not null, image_url text, added_at integer not null)''');
          await db.execute('''create table cached_listings (
            id text primary key, json text not null, position integer not null)''');
          await db.execute('''create table recently_viewed (
            listing_id text primary key, json text not null, viewed_at integer not null)''');
        },
      );
}
~~~
- [ ] Cache: after an **unfiltered** `browse()` succeeds, in one transaction `delete from cached_listings`, then insert each Listing with `position = index`.
- [ ] Recently viewed: `insert or replace`, then `delete from recently_viewed where listing_id not in (select listing_id from recently_viewed order by viewed_at desc limit 10)`.

## §13 AuthRepository + ListingRepository (`lib/data/supabase/`)
Use `final _db = Supabase.instance.client;` everywhere.

**SupabaseAuthRepository**
- [ ] `signInWithGoogle()`:
  ~~~dart
  await _db.auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: 'com.team.marketplace://login-callback',
    authScreenLaunchMode: LaunchMode.externalApplication,
  );
  ~~~
- [ ] `watchProfile()`: `_db.auth.onAuthStateChange.asyncMap((s) => s.session == null ? null : _fetchProfile(s.session!.user.id))`, where `_fetchProfile` does `from('profiles').select().eq('id', id).single()`. A new listener immediately receives the current session, so FE's `ref.invalidate` re-reads the Profile.
- [ ] `signOut()`: clear `cart_items` and `recently_viewed`, then `_db.auth.signOut()`.
- [ ] `updateDisplayName(name)`: `from('profiles').update({'display_name': name.trim()}).eq('id', uid)`.

**SupabaseListingRepository** — use `const _sel = '*, seller:profiles(display_name, avatar_url)';`
- [ ] `browse({query, category})`:
  ~~~dart
  try {
    var q = _db.from('listings').select(_sel).eq('status', 'active');
    if (category != null) q = q.eq('category', category.name);
    final text = query?.trim() ?? '';
    if (text.isNotEmpty) q = q.ilike('title', '%$text%');
    final rows = await q.order('created_at', ascending: false).limit(50);
    final list = rows.map(Listing.fromJson).toList();
    if (category == null && text.isEmpty) await _saveCache(list);
    return BrowseResult(listings: list, fromCache: false);
  } on PostgrestException {
    rethrow;                       // a real server error, not offline
  } catch (_) {
    // shortcut: any other error is treated as "offline"; fine for a demo.
    final cached = await _readCache();   // filter by category/text in Dart
    return BrowseResult(listings: cached, fromCache: true);
  }
  ~~~
- [ ] `getById`: `.select(_sel).eq('id', id).single()`.
- [ ] `bySeller(id, activeOnly)`: add `.eq('status','active')` only when `activeOnly`. Newest first.
- [ ] `byIds(ids)`: `.select(_sel).inFilter('id', ids)`. Return `[]` straight away if `ids` is empty.
- [ ] `create(draft)`:
  1. If `imagePath != null`: build the storage path as `'<uid>/<millis>.jpg'` (millis = `DateTime.now().millisecondsSinceEpoch`), call `_db.storage.from('listing-images').upload(path, File(draft.imagePath!))`, then `imageUrl = _db.storage.from('listing-images').getPublicUrl(path)`.
  2. `from('listings').insert({title, description, price, category: category.name, condition: 'like_new'|'good'|'fair', image_url}).select(_sel).single()`.
  3. Catch `PostgrestException` with `code == '42501'` (RLS violation, meaning Banned) → throw `BannedException`.
- [ ] `remove(id)`: `update({'status': 'removed'}).eq('id', id)`.
- [ ] `markViewed` / `recentlyViewed`: SQLite (§12), storing `jsonEncode(listing.toJson())`.

## §14 CartRepository — `SqliteCartRepository`
- [ ] `add(listing)`: `db.insert('cart_items', {...}, conflictAlgorithm: ConflictAlgorithm.ignore)`.
- [ ] `items()`: newest `added_at` first. `remove`, `removeMany` (`where: 'listing_id in (?,?,..)'`), `clear`.
- [ ] Rule C1 (can't add your own Listing) is checked by FE using the current Profile id. The server also enforces it in `checkout`.

## §15 Card helpers — `lib/core/card.dart` + `test/card_test.dart`
- [ ] Implement the five functions in contract.md. Strip spaces before checking. For expiry, the card is valid **through the end of** that month: `DateTime(2000 + yy, mm + 1)` must be after `now`.
- [ ] Test (`flutter test` must pass):
  ~~~dart
  test('card checks', () {
    final now = DateTime(2026, 12, 4);
    expect(cardNumberError('4242 4242 4242 4242'), isNull);
    expect(cardNumberError('4242'), isNotNull);
    expect(cardNumberError('4242 4242 4242 424a'), isNotNull);
    expect(expiryError('12/26', now: now), isNull);       // this month is still valid
    expect(expiryError('11/26', now: now), isNotNull);
    expect(expiryError('13/30', now: now), isNotNull);
    expect(expiryError('1230', now: now), isNotNull);
    expect(cvvError('123'), isNull);
    expect(cvvError('12'), isNotNull);
    expect(cardBrand('4242424242424242'), 'Visa');
    expect(cardBrand('5555555555554444'), 'Mastercard');
    expect(cardBrand('6011000000000000'), 'Card');
    expect(cardLast4('4242 4242 4242 1234'), '1234');
  });
  ~~~

## §16 AddressRepository
- [ ] `mine()`: `.eq('user_id', uid).order('is_default', ascending: false).order('created_at')`.
- [ ] `save(a)`: on **insert**, set `is_default = (the user has no Addresses yet)`. On **update**, never send `is_default`; that only changes through `setDefault`. This keeps the one-default unique index from failing.
- [ ] `setDefault(id)`: first `update({'is_default': false}).eq('user_id', uid).eq('is_default', true)`, **then** `update({'is_default': true}).eq('id', id)`. The order matters because of the unique index.
- [ ] `delete(id)`: if the deleted Address was the default and others remain, `setDefault` the newest remaining one.

## §17 OrderRepository
- [ ] `checkout(...)`:
  ~~~dart
  if (cardNumberError(card.number) != null || expiryError(card.expiry) != null || cvvError(card.cvv) != null) {
    throw ArgumentError('invalid card');
  }
  try {
    final id = await _db.rpc('checkout', params: {
      'p_listing_ids': listingIds,
      'p_address_id': addressId,
      'p_card_brand': cardBrand(card.number),
      'p_card_last4': cardLast4(card.number),
    });
    return id as String;
  } on PostgrestException catch (e) {
    switch (e.message) {
      case 'unavailable': throw ListingsUnavailableException();
      case 'banned': throw BannedException();
      case 'invalid_address': throw NoAddressException();
    }
    rethrow;
  }
  ~~~
- [ ] `mine()`: `from('orders').select('*, order_items(*, reviews(id))').eq('buyer_id', uid).order('created_at', ascending: false)`. Always filter by `buyer_id`, because Admins can read every Order.
- [ ] `getById(id)`: same select, `.eq('id', id).single()`.

## §18 ReviewRepository + AdminRepository
- [ ] `forSeller(id)`: `from('reviews').select('*, reviewer:profiles!reviews_reviewer_id_fkey(display_name, avatar_url)').eq('seller_id', id).order('created_at', ascending: false)`. The `!fkey` hint is required because reviews has two FKs to profiles.
- [ ] `ratingFor(id)`: `from('seller_ratings').select().eq('seller_id', id).maybeSingle()`. Return `SellerRating(average: 0, count: 0)` when it is null.
- [ ] `submit(...)`: `insert({'order_item_id', 'seller_id', 'rating', 'comment'})`. The unique `order_item_id` stops a second Review.
- [ ] `allListings()`: like browse, but with no status filter and limit 200.
- [ ] `allOrders()`: `from('orders').select('*, order_items(*, reviews(id))').order('created_at', ascending: false)`.
- [ ] `allProfiles()`: `from('profiles').select().order('display_name')`.
- [ ] `setBanned(id, b)`: `_db.rpc('admin_set_banned', params: {'p_user_id': id, 'p_banned': b})`.

## §19 Handoffs
**Handoff 1 (end of Day 1)** — tell FE these work with `FAKE=false`:
- [ ] Google sign-in → Profile row exists, and `watchProfile` emits it.
- [ ] Browse, search, category filter, detail, create with photo, remove.
- [ ] The Cart survives an app restart. Card helpers pass the test.
- [ ] §9 V1–V8 all give the expected result.

**Handoff 2 (Day 2, hour 3)**
- [ ] Addresses, Checkout (including the race in PRD demo step 7), Orders, Reviews, Admin all work on real data.
- [ ] Airplane mode: Home shows the cached Listings with `fromCache = true`.

## §20 Finish
- [ ] Run the whole PRD §9 demo script on a real device with FE.
- [ ] `flutter build apk --release --dart-define=FAKE=false --dart-define-from-file=env.json`, then install it and sign in once (this checks the INTERNET permission and the deep link in release mode).
- [ ] Check that `supabase/sql/*.sql` is committed, so the backend can be rebuilt from scratch.

### Known shortcuts (say these out loud in the demo if asked)
- Banned users are blocked by RLS, and the app signs them out. Their Google session itself isn't revoked.
- "Offline" means any non-server error during browse.
- Seeded Sellers have no auth account, so you can't sign in as them.
