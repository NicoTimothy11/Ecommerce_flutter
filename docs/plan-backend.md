# Backend plan — Supabase + Dart data layer

You own: the Supabase project, Google OAuth, the SQL, and the Dart data layer (§lib/data/§ except §lib/data/fake/§, plus §lib/core/card.dart§).
Read first: [PRD](PRD.md), [contract](contract.md), [GLOSSARY](../GLOSSARY.md), [ADR-0001](adr/0001-rbac-enforced-by-rls.md), [ADR-0002](adr/0002-checkout-as-single-rpc.md).

**How to use this plan:** every code block is a complete file or a complete SQL script. Copy the whole block. For a `.dart` file, replace the entire file content. For SQL, paste it into **Supabase → SQL Editor → New query** and click **Run**. Do the sections in order and tick each box.

**Replace these placeholders everywhere they appear:**
| Placeholder | Replace with |
|---|---|
| `com.team.marketplace` | your app id (`--org` + `.marketplace` from §0) |
| `YOUR-REF` | your Supabase project ref (from the project URL) |
| `ADMIN-EMAIL-HERE` | the Google email of the Admin account |

Rule: **never change a model or an interface in `contract.md` without telling the Frontend person.**

## Timeline
| Slot | Task | Section |
|---|---|---|
| Day 1, hour 0–1 | With FE: create the project, paste the shared files | §0 |
| Day 1, hour 1–3 | Supabase project, Google OAuth, SQL 01–05 | §1–§6 |
| Day 1, hour 3–4 | Seed data, status check, verification script | §7, §8b, §9 |
| Day 1, hour 4–6 | Android setup, then paste all Dart files and run `flutter analyze` | §10–§18 |
| Day 1, hour 6–8 | Card test, make the Admin, test each repository on a device → **Handoff 1** | §8, §15, §19 |
| Day 2, hour 0–3 | Fix whatever the FE finds while switching screens to real data → **Handoff 2** | §19 |
| Day 2, hour 3–8 | Run the PRD demo script with FE, build the APK | §20 |

---

## §0 Hour 1 together (Git Bash, in the empty repo folder)
- [ ] Create the project and add the packages:
  ~~~bash
  flutter create --org com.team --project-name marketplace --platforms android .
  flutter pub add flutter_riverpod go_router supabase_flutter sqflite path image_picker
  mkdir -p lib/core lib/data/fake lib/data/local lib/data/supabase lib/features supabase/sql
  printf 'env.json\n' >> .gitignore
  ~~~
- [ ] Create `env.example.json` (committed) and a copy named `env.json` (**not** committed). Fill in the real values in §1:
  ~~~json
  { "SUPABASE_URL": "https://YOUR-REF.supabase.co", "SUPABASE_ANON_KEY": "YOUR-ANON-OR-PUBLISHABLE-KEY" }
  ~~~
- [ ] Paste `lib/data/exceptions.dart`:
  ~~~dart
  class ListingsUnavailableException implements Exception {}

  class BannedException implements Exception {}

  class NoAddressException implements Exception {}
  ~~~
- [ ] Paste `lib/data/models.dart` (the full version, including JSON code, so FE gets it too):
  ~~~dart
  enum Role { customer, admin }

  enum ListingStatus { active, sold, removed }

  // Not called "Category": Flutter already has a class with that name.
  enum ListingCategory { electronics, clothing, furniture, books, sports, other }

  enum Condition {
    likeNew('like_new'),
    good('good'),
    fair('fair');

    const Condition(this.db);
    final String db;
    static Condition fromDb(String v) => values.firstWhere((c) => c.db == v);
  }

  double _num(dynamic v) => (v as num).toDouble();

  class Profile {
    const Profile({
      required this.id,
      required this.displayName,
      this.avatarUrl,
      required this.role,
      required this.isBanned,
    });

    final String id;
    final String displayName;
    final String? avatarUrl;
    final Role role;
    final bool isBanned;

    factory Profile.fromJson(Map<String, dynamic> j) => Profile(
          id: j['id'] as String,
          displayName: j['display_name'] as String,
          avatarUrl: j['avatar_url'] as String?,
          role: Role.values.byName(j['role'] as String),
          isBanned: j['is_banned'] as bool,
        );
  }

  class Listing {
    const Listing({
      required this.id,
      required this.sellerId,
      required this.sellerName,
      this.sellerAvatarUrl,
      required this.title,
      required this.description,
      required this.price,
      required this.category,
      required this.condition,
      this.imageUrl,
      required this.status,
      required this.createdAt,
    });

    final String id;
    final String sellerId;
    final String sellerName;
    final String? sellerAvatarUrl;
    final String title;
    final String description;
    final double price;
    final ListingCategory category;
    final Condition condition;
    final String? imageUrl;
    final ListingStatus status;
    final DateTime createdAt;

    factory Listing.fromJson(Map<String, dynamic> j) {
      final seller = j['seller'] as Map<String, dynamic>?;
      return Listing(
        id: j['id'] as String,
        sellerId: j['seller_id'] as String,
        sellerName: seller?['display_name'] as String? ?? 'Unknown',
        sellerAvatarUrl: seller?['avatar_url'] as String?,
        title: j['title'] as String,
        description: j['description'] as String? ?? '',
        price: _num(j['price']),
        category: ListingCategory.values.byName(j['category'] as String),
        condition: Condition.fromDb(j['condition'] as String),
        imageUrl: j['image_url'] as String?,
        status: ListingStatus.values.byName(j['status'] as String),
        createdAt: DateTime.parse(j['created_at'] as String),
      );
    }

    /// Same shape fromJson reads, so the SQLite cache round-trips.
    Map<String, dynamic> toJson() => {
          'id': id,
          'seller_id': sellerId,
          'seller': {'display_name': sellerName, 'avatar_url': sellerAvatarUrl},
          'title': title,
          'description': description,
          'price': price,
          'category': category.name,
          'condition': condition.db,
          'image_url': imageUrl,
          'status': status.name,
          'created_at': createdAt.toIso8601String(),
        };
  }

  class NewListing {
    const NewListing({
      required this.title,
      required this.description,
      required this.price,
      required this.category,
      required this.condition,
      this.imagePath,
    });

    final String title;
    final String description;
    final double price;
    final ListingCategory category;
    final Condition condition;
    final String? imagePath;
  }

  class BrowseResult {
    const BrowseResult({required this.listings, required this.fromCache});
    final List<Listing> listings;
    final bool fromCache;
  }

  class CartItem {
    const CartItem({
      required this.listingId,
      required this.sellerId,
      required this.title,
      required this.price,
      this.imageUrl,
      required this.addedAt,
    });

    final String listingId;
    final String sellerId;
    final String title;
    final double price;
    final String? imageUrl;
    final DateTime addedAt;

    factory CartItem.fromRow(Map<String, Object?> r) => CartItem(
          listingId: r['listing_id'] as String,
          sellerId: r['seller_id'] as String,
          title: r['title'] as String,
          price: (r['price'] as num).toDouble(),
          imageUrl: r['image_url'] as String?,
          addedAt: DateTime.fromMillisecondsSinceEpoch(r['added_at'] as int),
        );

    Map<String, Object?> toRow() => {
          'listing_id': listingId,
          'seller_id': sellerId,
          'title': title,
          'price': price,
          'image_url': imageUrl,
          'added_at': addedAt.millisecondsSinceEpoch,
        };
  }

  class Address {
    const Address({
      this.id,
      required this.label,
      required this.recipientName,
      required this.phone,
      required this.street,
      required this.city,
      required this.postalCode,
      this.isDefault = false,
    });

    final String? id;
    final String label;
    final String recipientName;
    final String phone;
    final String street;
    final String city;
    final String postalCode;
    final bool isDefault;

    factory Address.fromJson(Map<String, dynamic> j) => Address(
          id: j['id'] as String,
          label: j['label'] as String,
          recipientName: j['recipient_name'] as String,
          phone: j['phone'] as String,
          street: j['street'] as String,
          city: j['city'] as String,
          postalCode: j['postal_code'] as String,
          isDefault: j['is_default'] as bool,
        );

    /// Editable columns only. id and is_default are never sent from here.
    Map<String, dynamic> toFields() => {
          'label': label,
          'recipient_name': recipientName,
          'phone': phone,
          'street': street,
          'city': city,
          'postal_code': postalCode,
        };
  }

  class CardInput {
    const CardInput({required this.number, required this.expiry, required this.cvv});
    final String number;
    final String expiry;
    final String cvv;
  }

  class OrderItem {
    const OrderItem({
      required this.id,
      required this.listingId,
      required this.sellerId,
      required this.title,
      required this.price,
      this.imageUrl,
      required this.reviewed,
    });

    final String id;
    final String listingId;
    final String sellerId;
    final String title;
    final double price;
    final String? imageUrl;
    final bool reviewed;

    factory OrderItem.fromJson(Map<String, dynamic> j) {
      final r = j['reviews']; // object, null, or list depending on PostgREST version
      return OrderItem(
        id: j['id'] as String,
        listingId: j['listing_id'] as String,
        sellerId: j['seller_id'] as String,
        title: j['title'] as String,
        price: _num(j['price']),
        imageUrl: j['image_url'] as String?,
        reviewed: r is List ? r.isNotEmpty : r != null,
      );
    }
  }

  class Order {
    const Order({
      required this.id,
      required this.buyerId,
      required this.total,
      required this.cardBrand,
      required this.cardLast4,
      required this.shipRecipientName,
      required this.shipPhone,
      required this.shipStreet,
      required this.shipCity,
      required this.shipPostalCode,
      required this.createdAt,
      required this.items,
    });

    final String id;
    final String buyerId;
    final double total;
    final String cardBrand;
    final String cardLast4;
    final String shipRecipientName;
    final String shipPhone;
    final String shipStreet;
    final String shipCity;
    final String shipPostalCode;
    final DateTime createdAt;
    final List<OrderItem> items;

    factory Order.fromJson(Map<String, dynamic> j) => Order(
          id: j['id'] as String,
          buyerId: j['buyer_id'] as String,
          total: _num(j['total']),
          cardBrand: j['card_brand'] as String,
          cardLast4: j['card_last4'] as String,
          shipRecipientName: j['ship_recipient_name'] as String,
          shipPhone: j['ship_phone'] as String,
          shipStreet: j['ship_street'] as String,
          shipCity: j['ship_city'] as String,
          shipPostalCode: j['ship_postal_code'] as String,
          createdAt: DateTime.parse(j['created_at'] as String),
          items: ((j['order_items'] as List?) ?? const [])
              .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
              .toList(),
        );
  }

  class Review {
    const Review({
      required this.id,
      required this.sellerId,
      required this.reviewerName,
      this.reviewerAvatarUrl,
      required this.rating,
      required this.comment,
      required this.createdAt,
    });

    final String id;
    final String sellerId;
    final String reviewerName;
    final String? reviewerAvatarUrl;
    final int rating;
    final String comment;
    final DateTime createdAt;

    factory Review.fromJson(Map<String, dynamic> j) {
      final reviewer = j['reviewer'] as Map<String, dynamic>?;
      return Review(
        id: j['id'] as String,
        sellerId: j['seller_id'] as String,
        reviewerName: reviewer?['display_name'] as String? ?? 'Unknown',
        reviewerAvatarUrl: reviewer?['avatar_url'] as String?,
        rating: j['rating'] as int,
        comment: j['comment'] as String? ?? '',
        createdAt: DateTime.parse(j['created_at'] as String),
      );
    }
  }

  class SellerRating {
    const SellerRating({required this.average, required this.count});
    final double average;
    final int count;

    factory SellerRating.fromJson(Map<String, dynamic> j) =>
        SellerRating(average: _num(j['average']), count: j['review_count'] as int);
  }
  ~~~
- [ ] Paste `lib/data/repositories.dart`:
  ~~~dart
  import 'models.dart';

  abstract class AuthRepository {
    /// null = signed out. Re-reads the Profile each time it is listened to.
    Stream<Profile?> watchProfile();
    Future<void> signInWithGoogle();
    Future<void> signOut();
    Future<void> updateDisplayName(String name);
  }

  abstract class ListingRepository {
    Future<BrowseResult> browse({String? query, ListingCategory? category});
    Future<Listing> getById(String id);
    Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true});
    Future<List<Listing>> byIds(List<String> ids);
    Future<Listing> create(NewListing draft);
    Future<void> remove(String id);
    Future<void> markViewed(Listing listing);
    Future<List<Listing>> recentlyViewed();
  }

  abstract class CartRepository {
    Future<List<CartItem>> items();
    Future<void> add(Listing listing);
    Future<void> remove(String listingId);
    Future<void> removeMany(List<String> listingIds);
    Future<void> clear();
  }

  abstract class AddressRepository {
    Future<List<Address>> mine();
    Future<Address> save(Address address);
    Future<void> delete(String id);
    Future<void> setDefault(String id);
  }

  abstract class OrderRepository {
    Future<String> checkout({
      required List<String> listingIds,
      required String addressId,
      required CardInput card,
    });
    Future<List<Order>> mine();
    Future<Order> getById(String id);
  }

  abstract class ReviewRepository {
    Future<List<Review>> forSeller(String sellerId);
    Future<SellerRating> ratingFor(String sellerId);
    Future<void> submit({
      required String orderItemId,
      required String sellerId,
      required int rating,
      required String comment,
    });
  }

  abstract class AdminRepository {
    Future<List<Listing>> allListings();
    Future<List<Order>> allOrders();
    Future<List<Profile>> allProfiles();
    Future<void> setBanned(String userId, bool banned);
  }
  ~~~
- [ ] FE now creates `lib/data/fake/fakes.dart` and a fakes-only `lib/data/providers.dart`. You replace `providers.dart` with the real switch in §18.
- [ ] Commit and push to `main`. From now on, each of you works on your own branch and merges to `main` at least every few hours.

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
values ('listing-images', 'listing-images', true)
on conflict (id) do nothing;

drop policy if exists "listing-images: upload own folder" on storage.objects;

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
- [ ] Check with `select count(*) from public.listings;` (expect 18) and `select * from public.seller_ratings;` (expect 5 rows).

## §8 SQL 07 — Make the Admin
Sign in once in the app with the Admin's Google account first (that creates its Profile), then run:
~~~sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'ADMIN-EMAIL-HERE');
~~~

## §8b Already ran the SQL? Check before re-running
SQL 01–07 has **not changed** since the first version of this plan, so you don't need to run it again. Running a script a second time fails with "already exists". Because the SQL Editor runs each query as one transaction, that failed run **changed nothing**. The one exception is the seed (§7): it has no "already exists" check, so a second run adds duplicate Listings and Reviews.

- [ ] Run this status check. Every column should match its name:
  ~~~sql
  select
    (select count(*) from pg_tables where schemaname = 'public'
       and tablename in ('profiles','listings','addresses','orders','order_items','reviews'))  as tables_expect_6,
    (select count(*) from pg_views where schemaname = 'public' and viewname = 'seller_ratings')  as view_expect_1,
    (select count(*) from pg_proc where pronamespace = 'public'::regnamespace
       and proname in ('handle_new_user','is_admin','is_banned','checkout','admin_set_banned')) as functions_expect_5,
    (select count(*) from pg_trigger where tgname = 'on_auth_user_created')                     as trigger_expect_1,
    (select count(*) from pg_policies where schemaname = 'public')                              as policies_expect_11,
    (select count(*) from storage.buckets where id = 'listing-images')                          as bucket_expect_1,
    (select count(*) from pg_policies where schemaname = 'storage'
       and policyname = 'listing-images: upload own folder')                                    as storage_policy_expect_1,
    (select count(*) from public.profiles where id::text like '00000000-0000-0000-0000-%')      as fake_sellers_expect_5,
    (select count(*) from public.listings where seller_id::text like '00000000-0000-0000-0000-%') as seed_listings_expect_18,
    (select count(*) from public.reviews where order_item_id is null)                           as seed_reviews_expect_15,
    (select count(*) from auth.users u where not exists (select 1 from public.profiles p where p.id = u.id)) as users_without_profile_expect_0;
  ~~~
- [ ] **What to do when a number is off:**

| Column off | Run |
|---|---|
| `seed_listings` = 36 or `seed_reviews` = 30 (seed ran twice) | **Fix A** |
| `users_without_profile` > 0 (someone signed in before §3 existed) | **Fix B** |
| Anything else (a table, function, policy or bucket is missing) | **Fix C** (start over), then §2–§7 again, then §8 |

**Fix A — remove duplicate seed rows** (keeps one copy of each, and never deletes a Listing that was already bought):
~~~sql
delete from public.listings l
using (
  select id, row_number() over (partition by seller_id, title order by created_at desc) as rn
  from public.listings
  where seller_id::text like '00000000-0000-0000-0000-%'
) d
where l.id = d.id and d.rn > 1
  and not exists (select 1 from public.order_items oi where oi.listing_id = l.id);

delete from public.reviews r
using (
  select id, row_number() over (partition by seller_id, reviewer_id, comment order by created_at) as rn
  from public.reviews
  where order_item_id is null
) d
where r.id = d.id and d.rn > 1;
~~~

**Fix B — create missing Profiles for existing Google users:**
~~~sql
insert into public.profiles (id, display_name, avatar_url)
select id,
       left(coalesce(raw_user_meta_data->>'full_name', raw_user_meta_data->>'name', split_part(email, '@', 1), 'New user'), 50),
       coalesce(raw_user_meta_data->>'avatar_url', raw_user_meta_data->>'picture')
from auth.users
on conflict (id) do nothing;
~~~

**Fix C — start over** (**deletes all marketplace data**: Listings, Orders, Addresses, Reviews, Profiles. Google accounts in Authentication stay). Run it, then §2, §3, §4, §5, §6, §7 in order, then **Fix B**, then §8:
~~~sql
drop trigger if exists on_auth_user_created on auth.users;
drop view if exists public.seller_ratings;
drop table if exists public.reviews, public.order_items, public.orders,
                     public.addresses, public.listings, public.profiles cascade;
drop function if exists public.handle_new_user(), public.is_admin(), public.is_banned(),
                        public.checkout(uuid[], uuid, text, text), public.admin_set_banned(uuid, boolean);
drop policy if exists "listing-images: upload own folder" on storage.objects;
-- The bucket itself stays: §6 skips it if it already exists.
~~~

## §9 Verification script (run before Handoff 1)
How these work: the SQL Editor runs a whole query as **one transaction**. Each test switches to a user (`set_config` + `set local role`) and **ends with the expected error**, so the error undoes every write in that test. Paste **one block per query tab**, click Run, and compare the result with the `-- expect` line.

- [ ] **V1 — Checkout works, then blocks a double sale** (as fake user 2):
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  insert into public.addresses (recipient_name, phone, street, city, postal_code, is_default)
  values ('Test', '0900', '1 Main St', 'City', '1000', true);

  create temp table t_pick on commit drop as
    select id from public.listings
    where seller_id = '00000000-0000-0000-0000-000000000001' and status = 'active'
    order by created_at limit 1;

  -- first purchase: succeeds
  select public.checkout(array(select id from t_pick), (select id from public.addresses limit 1), 'Visa', '4242');
  -- same item again
  select public.checkout(array(select id from t_pick), (select id from public.addresses limit 1), 'Visa', '4242');
  -- expect: ERROR: unavailable   (and nothing is saved)
  ~~~
- [ ] **V2 — Can't buy your own Listing** (as user 2):
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  insert into public.addresses (recipient_name, phone, street, city, postal_code, is_default)
  values ('Test', '0900', '1 Main St', 'City', '1000', true);

  select public.checkout(
    array(select id from public.listings where seller_id = '00000000-0000-0000-0000-000000000002' and status = 'active' limit 1),
    (select id from public.addresses limit 1), 'Visa', '4242');
  -- expect: ERROR: unavailable
  ~~~
- [ ] **V3 — Can't make yourself Admin:**
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  update public.profiles set role = 'admin' where id = auth.uid();
  -- expect: ERROR: permission denied for table profiles
  ~~~
- [ ] **V4 — Can't create an Order directly:**
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  insert into public.orders (buyer_id, total, card_brand, card_last4,
    ship_recipient_name, ship_phone, ship_street, ship_city, ship_postal_code)
  values (auth.uid(), 1, 'Visa', '4242', 'a', 'b', 'c', 'd', 'e');
  -- expect: ERROR: new row violates row-level security policy for table "orders"
  ~~~
- [ ] **V5 — Can't remove someone else's Listing** (no error expected; it should change 0 rows):
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  with changed as (
    update public.listings set status = 'removed'
    where seller_id = '00000000-0000-0000-0000-000000000001'
    returning id
  )
  select count(*) as rows_changed from changed;
  -- expect: rows_changed = 0
  -- If it is NOT 0, RLS is broken AND those rows were really removed: fix §4, then run
  --   update public.listings set status = 'active' where status = 'removed';   (as postgres)
  ~~~
- [ ] **V6 — Can't review without buying:**
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  insert into public.reviews (seller_id, rating, comment)
  values ('00000000-0000-0000-0000-000000000001', 1, 'fake');
  -- expect: ERROR: new row violates row-level security policy for table "reviews"
  ~~~
- [ ] **V7 — A Customer can't ban:**
  ~~~sql
  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  select public.admin_set_banned('00000000-0000-0000-0000-000000000001', true);
  -- expect: ERROR: forbidden
  ~~~
- [ ] **V8 — A Banned user can't create a Listing** (the ban is undone by the error too):
  ~~~sql
  update public.profiles set is_banned = true where id = '00000000-0000-0000-0000-000000000002';

  select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000002","role":"authenticated"}', true);
  set local role authenticated;

  insert into public.listings (title, price, category, condition)
  values ('Test item', 5, 'other', 'good');
  -- expect: ERROR: new row violates row-level security policy for table "listings"
  ~~~
- [ ] **V9 — Admin sees every Order** (run after §8 and after at least one real Checkout from the app):
  ~~~sql
  select set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = 'ADMIN-EMAIL-HERE'), 'role', 'authenticated')::text, true);
  set local role authenticated;

  select (select count(*) from public.orders) as admin_sees;
  -- expect: the same number as running "select count(*) from public.orders;" without the first two lines
  ~~~

## §10 Android setup and `main.dart`
- [ ] Replace `android/app/src/main/AndroidManifest.xml` with the file below. It is the default `flutter create` manifest plus three additions, each marked `ADDED`. If your generated file has other lines this one lacks, keep those lines and only copy the `ADDED` parts.
  ~~~xml
  <manifest xmlns:android="http://schemas.android.com/apk/res/android">
      <!-- ADDED: release builds have no internet without this -->
      <uses-permission android:name="android.permission.INTERNET"/>

      <application
          android:label="marketplace"
          android:name="${applicationName}"
          android:icon="@mipmap/ic_launcher">
          <activity
              android:name=".MainActivity"
              android:exported="true"
              android:launchMode="singleTop"
              android:taskAffinity=""
              android:theme="@style/LaunchTheme"
              android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
              android:hardwareAccelerated="true"
              android:windowSoftInputMode="adjustResize">
              <meta-data
                android:name="io.flutter.embedding.android.NormalTheme"
                android:resource="@style/NormalTheme"
                />
              <intent-filter>
                  <action android:name="android.intent.action.MAIN"/>
                  <category android:name="android.intent.category.LAUNCHER"/>
              </intent-filter>

              <!-- ADDED: Google sign-in returns to the app through this link -->
              <intent-filter>
                  <action android:name="android.intent.action.VIEW" />
                  <category android:name="android.intent.category.DEFAULT" />
                  <category android:name="android.intent.category.BROWSABLE" />
                  <data android:scheme="com.team.marketplace" android:host="login-callback" />
              </intent-filter>
          </activity>
          <meta-data
              android:name="flutterEmbedding"
              android:value="2" />
      </application>
      <queries>
          <intent>
              <action android:name="android.intent.action.PROCESS_TEXT"/>
              <data android:mimeType="text/plain"/>
          </intent>
          <!-- ADDED: lets the app open the browser for Google sign-in -->
          <intent>
              <action android:name="android.intent.action.VIEW" />
              <data android:scheme="https" />
          </intent>
      </queries>
  </manifest>
  ~~~
- [ ] Replace `lib/main.dart` (FE writes the `App` widget in `lib/app.dart`):
  ~~~dart
  import 'package:flutter/material.dart';
  import 'package:flutter_riverpod/flutter_riverpod.dart';
  import 'package:supabase_flutter/supabase_flutter.dart';

  import 'app.dart';
  import 'data/providers.dart';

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

## §11 SQLite — `lib/data/local/db.dart`
- [ ] Paste:
  ~~~dart
  import 'dart:convert';

  import 'package:path/path.dart' as p;
  import 'package:sqflite/sqflite.dart';

  import '../models.dart';

  class LocalDb {
    LocalDb._();

    static Database? _db;

    static Future<Database> get() async => _db ??= await openDatabase(
          p.join(await getDatabasesPath(), 'marketplace.db'),
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              create table cart_items (
                listing_id text primary key,
                seller_id  text not null,
                title      text not null,
                price      real not null,
                image_url  text,
                added_at   integer not null
              )''');
            await db.execute('''
              create table cached_listings (
                id       text primary key,
                json     text not null,
                position integer not null
              )''');
            await db.execute('''
              create table recently_viewed (
                listing_id text primary key,
                json       text not null,
                viewed_at  integer not null
              )''');
          },
        );

    static Listing _decode(Object? json) =>
        Listing.fromJson(jsonDecode(json as String) as Map<String, dynamic>);

    /// Replaces the offline cache with the latest unfiltered browse result.
    static Future<void> saveListingCache(List<Listing> listings) async {
      final db = await get();
      await db.transaction((txn) async {
        await txn.delete('cached_listings');
        for (var i = 0; i < listings.length; i++) {
          await txn.insert('cached_listings', {
            'id': listings[i].id,
            'json': jsonEncode(listings[i].toJson()),
            'position': i,
          });
        }
      });
    }

    static Future<List<Listing>> readListingCache() async {
      final db = await get();
      final rows = await db.query('cached_listings', orderBy: 'position');
      return rows.map((r) => _decode(r['json'])).toList();
    }

    static Future<void> markViewed(Listing listing) async {
      final db = await get();
      await db.insert(
        'recently_viewed',
        {
          'listing_id': listing.id,
          'json': jsonEncode(listing.toJson()),
          'viewed_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await db.execute('''
        delete from recently_viewed where listing_id not in (
          select listing_id from recently_viewed order by viewed_at desc limit 10
        )''');
    }

    static Future<List<Listing>> recentlyViewed() async {
      final db = await get();
      final rows = await db.query('recently_viewed', orderBy: 'viewed_at desc');
      return rows.map((r) => _decode(r['json'])).toList();
    }

    /// Called on sign-out: the Cart and history belong to the user who leaves.
    static Future<void> clearUserData() async {
      final db = await get();
      await db.delete('cart_items');
      await db.delete('recently_viewed');
    }
  }
  ~~~
- [ ] Paste `lib/data/local/cart_repository.dart`:
  ~~~dart
  import 'package:sqflite/sqflite.dart';

  import '../models.dart';
  import '../repositories.dart';
  import 'db.dart';

  class SqliteCartRepository implements CartRepository {
    @override
    Future<List<CartItem>> items() async {
      final db = await LocalDb.get();
      final rows = await db.query('cart_items', orderBy: 'added_at desc');
      return rows.map(CartItem.fromRow).toList();
    }

    @override
    Future<void> add(Listing listing) async {
      final db = await LocalDb.get();
      final item = CartItem(
        listingId: listing.id,
        sellerId: listing.sellerId,
        title: listing.title,
        price: listing.price,
        imageUrl: listing.imageUrl,
        addedAt: DateTime.now(),
      );
      await db.insert('cart_items', item.toRow(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    @override
    Future<void> remove(String listingId) async {
      final db = await LocalDb.get();
      await db.delete('cart_items', where: 'listing_id = ?', whereArgs: [listingId]);
    }

    @override
    Future<void> removeMany(List<String> listingIds) async {
      if (listingIds.isEmpty) return;
      final db = await LocalDb.get();
      final marks = List.filled(listingIds.length, '?').join(',');
      await db.delete('cart_items', where: 'listing_id in ($marks)', whereArgs: listingIds);
    }

    @override
    Future<void> clear() async {
      final db = await LocalDb.get();
      await db.delete('cart_items');
    }
  }
  ~~~

## §12 Auth — `lib/data/supabase/auth_repository.dart`
- [ ] Paste (change the scheme in `kAuthRedirect` to match the Android manifest):
  ~~~dart
  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../local/db.dart';
  import '../models.dart';
  import '../repositories.dart';

  const kAuthRedirect = 'com.team.marketplace://login-callback';

  class SupabaseAuthRepository implements AuthRepository {
    SupabaseClient get _db => Supabase.instance.client;

    @override
    Stream<Profile?> watchProfile() =>
        _db.auth.onAuthStateChange.asyncMap<Profile?>((state) async {
          final user = state.session?.user;
          if (user == null) return null;
          final row = await _db.from('profiles').select().eq('id', user.id).single();
          return Profile.fromJson(row);
        });

    @override
    Future<void> signInWithGoogle() async {
      await _db.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kAuthRedirect,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
    }

    @override
    Future<void> signOut() async {
      await LocalDb.clearUserData();
      await _db.auth.signOut();
    }

    @override
    Future<void> updateDisplayName(String name) async {
      await _db
          .from('profiles')
          .update({'display_name': name.trim()})
          .eq('id', _db.auth.currentUser!.id);
    }
  }
  ~~~
  If `LaunchMode` shows as undefined, run `flutter pub add url_launcher` and add `import 'package:url_launcher/url_launcher.dart' show LaunchMode;`.

## §13 Listings — `lib/data/supabase/listing_repository.dart`
- [ ] Paste:
  ~~~dart
  import 'dart:io';

  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../exceptions.dart';
  import '../local/db.dart';
  import '../models.dart';
  import '../repositories.dart';

  /// Every Listing query uses this, so sellerName/sellerAvatarUrl are filled.
  const kListingSelect = '*, seller:profiles(display_name, avatar_url)';
  const _bucket = 'listing-images';

  class SupabaseListingRepository implements ListingRepository {
    SupabaseClient get _db => Supabase.instance.client;
    String get _uid => _db.auth.currentUser!.id;

    @override
    Future<BrowseResult> browse({String? query, ListingCategory? category}) async {
      final text = query?.trim() ?? '';
      try {
        var q = _db.from('listings').select(kListingSelect).eq('status', 'active');
        if (category != null) q = q.eq('category', category.name);
        if (text.isNotEmpty) q = q.ilike('title', '%$text%');
        final rows = await q.order('created_at', ascending: false).limit(50);
        final list = rows.map(Listing.fromJson).toList();
        if (category == null && text.isEmpty) await LocalDb.saveListingCache(list);
        return BrowseResult(listings: list, fromCache: false);
      } on PostgrestException {
        rethrow; // the server answered with an error: not an offline case
      } catch (_) {
        // shortcut: any other failure is treated as "offline"; fine for a demo.
        final lower = text.toLowerCase();
        final cached = await LocalDb.readListingCache();
        return BrowseResult(
          listings: cached
              .where((l) => category == null || l.category == category)
              .where((l) => l.title.toLowerCase().contains(lower))
              .toList(),
          fromCache: true,
        );
      }
    }

    @override
    Future<Listing> getById(String id) async {
      final row = await _db.from('listings').select(kListingSelect).eq('id', id).single();
      return Listing.fromJson(row);
    }

    @override
    Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true}) async {
      var q = _db.from('listings').select(kListingSelect).eq('seller_id', sellerId);
      if (activeOnly) q = q.eq('status', 'active');
      final rows = await q.order('created_at', ascending: false);
      return rows.map(Listing.fromJson).toList();
    }

    @override
    Future<List<Listing>> byIds(List<String> ids) async {
      if (ids.isEmpty) return [];
      final rows = await _db.from('listings').select(kListingSelect).inFilter('id', ids);
      return rows.map(Listing.fromJson).toList();
    }

    @override
    Future<Listing> create(NewListing draft) async {
      String? imageUrl;
      final localPath = draft.imagePath;
      if (localPath != null) {
        final millis = DateTime.now().millisecondsSinceEpoch;
        final storagePath = '$_uid/$millis.jpg'; // first folder must be the user id (storage policy)
        await _db.storage.from(_bucket).upload(storagePath, File(localPath));
        imageUrl = _db.storage.from(_bucket).getPublicUrl(storagePath);
      }
      try {
        final row = await _db
            .from('listings')
            .insert({
              'title': draft.title.trim(),
              'description': draft.description.trim(),
              'price': draft.price,
              'category': draft.category.name,
              'condition': draft.condition.db,
              'image_url': imageUrl,
            })
            .select(kListingSelect)
            .single();
        return Listing.fromJson(row);
      } on PostgrestException catch (e) {
        if (e.code == '42501') throw BannedException(); // RLS refused: user is banned
        rethrow;
      }
    }

    @override
    Future<void> remove(String id) async {
      await _db.from('listings').update({'status': 'removed'}).eq('id', id);
    }

    @override
    Future<void> markViewed(Listing listing) => LocalDb.markViewed(listing);

    @override
    Future<List<Listing>> recentlyViewed() => LocalDb.recentlyViewed();
  }
  ~~~

## §14 Addresses — `lib/data/supabase/address_repository.dart`
- [ ] Paste:
  ~~~dart
  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../models.dart';
  import '../repositories.dart';

  class SupabaseAddressRepository implements AddressRepository {
    SupabaseClient get _db => Supabase.instance.client;
    String get _uid => _db.auth.currentUser!.id;

    @override
    Future<List<Address>> mine() async {
      final rows = await _db
          .from('addresses')
          .select()
          .eq('user_id', _uid)
          .order('is_default', ascending: false)
          .order('created_at');
      return rows.map(Address.fromJson).toList();
    }

    @override
    Future<Address> save(Address address) async {
      final id = address.id;
      if (id == null) {
        // The first Address becomes the default. Afterwards only setDefault changes it.
        final existing = await _db.from('addresses').select('id').eq('user_id', _uid);
        final row = await _db
            .from('addresses')
            .insert({...address.toFields(), 'is_default': existing.isEmpty})
            .select()
            .single();
        return Address.fromJson(row);
      }
      final row = await _db.from('addresses').update(address.toFields()).eq('id', id).select().single();
      return Address.fromJson(row);
    }

    @override
    Future<void> delete(String id) async {
      final deleted = await _db.from('addresses').delete().eq('id', id).select().maybeSingle();
      if (deleted == null || deleted['is_default'] != true) return;
      final rest = await _db
          .from('addresses')
          .select('id')
          .eq('user_id', _uid)
          .order('created_at', ascending: false)
          .limit(1);
      if (rest.isNotEmpty) await setDefault(rest.first['id'] as String);
    }

    @override
    Future<void> setDefault(String id) async {
      // Order matters: the unique index allows only one default at a time.
      await _db.from('addresses').update({'is_default': false}).eq('user_id', _uid).eq('is_default', true);
      await _db.from('addresses').update({'is_default': true}).eq('id', id);
    }
  }
  ~~~

## §15 Card helpers — `lib/core/card.dart` + `test/card_test.dart`
- [ ] Paste `lib/core/card.dart`:
  ~~~dart
  // Format checks only. The card is never charged (see PRD).
  String _digits(String s) => s.replaceAll(' ', '');

  String? cardNumberError(String input) =>
      RegExp(r'^\d{16}$').hasMatch(_digits(input)) ? null : 'Enter the 16-digit card number';

  String? expiryError(String input, {DateTime? now}) {
    final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(input.trim());
    if (m == null) return 'Use MM/YY';
    final month = int.parse(m.group(1)!);
    final year = 2000 + int.parse(m.group(2)!);
    if (month < 1 || month > 12) return 'Invalid month';
    // Valid through the last day of the expiry month.
    final firstDayAfter = DateTime(year, month + 1);
    return firstDayAfter.isAfter(now ?? DateTime.now()) ? null : 'Card has expired';
  }

  String? cvvError(String input) =>
      RegExp(r'^\d{3}$').hasMatch(input.trim()) ? null : 'Enter the 3-digit CVV';

  String cardBrand(String number) {
    final d = _digits(number);
    if (d.startsWith('4')) return 'Visa';
    final firstTwo = d.length >= 2 ? int.tryParse(d.substring(0, 2)) : null;
    if (firstTwo != null && firstTwo >= 51 && firstTwo <= 55) return 'Mastercard';
    return 'Card';
  }

  String cardLast4(String number) {
    final d = _digits(number);
    return d.length >= 4 ? d.substring(d.length - 4) : d;
  }
  ~~~
- [ ] Replace `test/widget_test.dart` (the counter test from `flutter create` fails once FE replaces the app) by **deleting it**, then paste `test/card_test.dart`:
  ~~~dart
  import 'package:flutter_test/flutter_test.dart';
  import 'package:marketplace/core/card.dart';

  void main() {
    final now = DateTime(2026, 12, 4);

    test('card number needs 16 digits, spaces allowed', () {
      expect(cardNumberError('4242 4242 4242 4242'), isNull);
      expect(cardNumberError('4242'), isNotNull);
      expect(cardNumberError('4242 4242 4242 424a'), isNotNull);
    });

    test('expiry is valid through the end of its month', () {
      expect(expiryError('12/26', now: now), isNull);
      expect(expiryError('11/26', now: now), isNotNull);
      expect(expiryError('13/30', now: now), isNotNull);
      expect(expiryError('1230', now: now), isNotNull);
    });

    test('cvv needs 3 digits', () {
      expect(cvvError('123'), isNull);
      expect(cvvError('12'), isNotNull);
    });

    test('brand and last 4', () {
      expect(cardBrand('4242424242424242'), 'Visa');
      expect(cardBrand('5555555555554444'), 'Mastercard');
      expect(cardBrand('6011000000000000'), 'Card');
      expect(cardLast4('4242 4242 4242 1234'), '1234');
    });
  }
  ~~~
- [ ] Run `flutter test test/card_test.dart` → expect `All tests passed!`

## §16 Orders — `lib/data/supabase/order_repository.dart`
- [ ] Paste:
  ~~~dart
  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../../core/card.dart';
  import '../exceptions.dart';
  import '../models.dart';
  import '../repositories.dart';

  const kOrderSelect = '*, order_items(*, reviews(id))';

  class SupabaseOrderRepository implements OrderRepository {
    SupabaseClient get _db => Supabase.instance.client;

    @override
    Future<String> checkout({
      required List<String> listingIds,
      required String addressId,
      required CardInput card,
    }) async {
      if (cardNumberError(card.number) != null ||
          expiryError(card.expiry) != null ||
          cvvError(card.cvv) != null) {
        throw ArgumentError('invalid card');
      }
      try {
        // Only the brand and last 4 digits leave the phone.
        final id = await _db.rpc('checkout', params: {
          'p_listing_ids': listingIds,
          'p_address_id': addressId,
          'p_card_brand': cardBrand(card.number),
          'p_card_last4': cardLast4(card.number),
        });
        return id as String;
      } on PostgrestException catch (e) {
        switch (e.message) {
          case 'unavailable':
            throw ListingsUnavailableException();
          case 'banned':
            throw BannedException();
          case 'invalid_address':
            throw NoAddressException();
        }
        rethrow;
      }
    }

    @override
    Future<List<Order>> mine() async {
      // Filter by buyer: an Admin's RLS would otherwise return everyone's Orders.
      final rows = await _db
          .from('orders')
          .select(kOrderSelect)
          .eq('buyer_id', _db.auth.currentUser!.id)
          .order('created_at', ascending: false);
      return rows.map(Order.fromJson).toList();
    }

    @override
    Future<Order> getById(String id) async {
      final row = await _db.from('orders').select(kOrderSelect).eq('id', id).single();
      return Order.fromJson(row);
    }
  }
  ~~~

## §17 Reviews + Admin
- [ ] Paste `lib/data/supabase/review_repository.dart`:
  ~~~dart
  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../models.dart';
  import '../repositories.dart';

  // reviews has two FKs to profiles, so the join names which one to follow.
  const _reviewSelect = '*, reviewer:profiles!reviews_reviewer_id_fkey(display_name, avatar_url)';

  class SupabaseReviewRepository implements ReviewRepository {
    SupabaseClient get _db => Supabase.instance.client;

    @override
    Future<List<Review>> forSeller(String sellerId) async {
      final rows = await _db
          .from('reviews')
          .select(_reviewSelect)
          .eq('seller_id', sellerId)
          .order('created_at', ascending: false);
      return rows.map(Review.fromJson).toList();
    }

    @override
    Future<SellerRating> ratingFor(String sellerId) async {
      final row = await _db.from('seller_ratings').select().eq('seller_id', sellerId).maybeSingle();
      return row == null ? const SellerRating(average: 0, count: 0) : SellerRating.fromJson(row);
    }

    @override
    Future<void> submit({
      required String orderItemId,
      required String sellerId,
      required int rating,
      required String comment,
    }) async {
      await _db.from('reviews').insert({
        'order_item_id': orderItemId,
        'seller_id': sellerId,
        'rating': rating,
        'comment': comment.trim(),
      });
    }
  }
  ~~~
- [ ] Paste `lib/data/supabase/admin_repository.dart`:
  ~~~dart
  import 'package:supabase_flutter/supabase_flutter.dart';

  import '../models.dart';
  import '../repositories.dart';
  import 'listing_repository.dart';
  import 'order_repository.dart';

  // Every query here relies on RLS's is_admin(): a Customer calling them gets only their own rows.
  class SupabaseAdminRepository implements AdminRepository {
    SupabaseClient get _db => Supabase.instance.client;

    @override
    Future<List<Listing>> allListings() async {
      final rows = await _db
          .from('listings')
          .select(kListingSelect)
          .order('created_at', ascending: false)
          .limit(200);
      return rows.map(Listing.fromJson).toList();
    }

    @override
    Future<List<Order>> allOrders() async {
      final rows = await _db.from('orders').select(kOrderSelect).order('created_at', ascending: false);
      return rows.map(Order.fromJson).toList();
    }

    @override
    Future<List<Profile>> allProfiles() async {
      final rows = await _db.from('profiles').select().order('display_name');
      return rows.map(Profile.fromJson).toList();
    }

    @override
    Future<void> setBanned(String userId, bool banned) async {
      await _db.rpc('admin_set_banned', params: {'p_user_id': userId, 'p_banned': banned});
    }
  }
  ~~~

## §18 The FAKE switch — `lib/data/providers.dart`
- [ ] First pull FE's branch so `lib/data/fake/fakes.dart` exists. Then replace `lib/data/providers.dart`:
  ~~~dart
  import 'package:flutter_riverpod/flutter_riverpod.dart';

  import 'fake/fakes.dart';
  import 'local/cart_repository.dart';
  import 'repositories.dart';
  import 'supabase/address_repository.dart';
  import 'supabase/admin_repository.dart';
  import 'supabase/auth_repository.dart';
  import 'supabase/listing_repository.dart';
  import 'supabase/order_repository.dart';
  import 'supabase/review_repository.dart';

  /// flutter run                     -> fakes (default)
  /// flutter run --dart-define=FAKE=false --dart-define-from-file=env.json -> real Supabase
  const useFakes = bool.fromEnvironment('FAKE', defaultValue: true);

  final authRepoProvider = Provider<AuthRepository>(
      (ref) => useFakes ? FakeAuthRepository() : SupabaseAuthRepository());
  final listingRepoProvider = Provider<ListingRepository>(
      (ref) => useFakes ? FakeListingRepository() : SupabaseListingRepository());
  final cartRepoProvider = Provider<CartRepository>(
      (ref) => useFakes ? FakeCartRepository() : SqliteCartRepository());
  final addressRepoProvider = Provider<AddressRepository>(
      (ref) => useFakes ? FakeAddressRepository() : SupabaseAddressRepository());
  final orderRepoProvider = Provider<OrderRepository>(
      (ref) => useFakes ? FakeOrderRepository() : SupabaseOrderRepository());
  final reviewRepoProvider = Provider<ReviewRepository>(
      (ref) => useFakes ? FakeReviewRepository() : SupabaseReviewRepository());
  final adminRepoProvider = Provider<AdminRepository>(
      (ref) => useFakes ? FakeAdminRepository() : SupabaseAdminRepository());
  ~~~
- [ ] Run `flutter analyze` → expect **no errors** (warnings and info are fine).
- [ ] Run the real app: `flutter run --dart-define=FAKE=false --dart-define-from-file=env.json`

## §19 Handoffs
**Handoff 1 (end of Day 1)** — check each of these on a device with `FAKE=false`, then tell FE:
- [ ] Google sign-in opens the browser and returns to the app. In Supabase **Table Editor → profiles** your row exists.
- [ ] §8 is done for the Admin account.
- [ ] Browse, search, category filter, Listing detail, create with a photo (the file appears in **Storage → listing-images**), remove.
- [ ] The Cart survives an app restart.
- [ ] `flutter test` passes. §9 V1–V8 all match their `expect` lines.

**Handoff 2 (Day 2, hour 3)**
- [ ] Addresses, Checkout (including the race in PRD demo step 7), Orders, Reviews and Admin all work on real data.
- [ ] Airplane mode: Home shows the cached Listings with the offline banner.

## §20 Finish
- [ ] Run the whole PRD §9 demo script on a real device with FE.
- [ ] Build and install the release APK, then sign in once (this checks the INTERNET permission and the deep link in a release build):
  ~~~bash
  flutter build apk --release --dart-define=FAKE=false --dart-define-from-file=env.json
  flutter install
  ~~~
- [ ] Check that `supabase/sql/*.sql` is committed, so the backend can be rebuilt from scratch.

## Troubleshooting
| Symptom | Fix |
|---|---|
| After Google sign-in the browser stays open / says "redirect not allowed" | The redirect URL in Supabase **URL Configuration** must match `kAuthRedirect` and the manifest scheme exactly. |
| "Access blocked: app has not completed verification" | Add that Google account under **OAuth consent screen → Test users**. |
| `PostgrestException ... permission denied` on a select | §4 (RLS) wasn't run, or a policy name has a typo. Re-run §4. |
| `42501` when creating a Listing | The user is banned, or `seller_id` isn't the signed-in user. |
| Upload fails with 403 | §6 wasn't run, or the path doesn't start with the user id. |
| `Could not find a relationship between 'reviews' and 'profiles'` | The FK name differs. Run `select conname from pg_constraint where conrelid = 'public.reviews'::regclass;` and put the reviewer FK name into `_reviewSelect`. |

### Known shortcuts (say these out loud in the demo if asked)
- Banned users are blocked by RLS, and the app signs them out. Their Google session itself isn't revoked.
- "Offline" means any non-server error during browse.
- Seeded Sellers have no auth account, so you can't sign in as them.
