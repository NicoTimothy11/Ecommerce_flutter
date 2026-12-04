# PRD — Second-hand Marketplace (Flutter)

| | |
|---|---|
| Team | 2 people: **Backend** (Supabase + Dart data layer) and **Frontend** (screens + navigation) |
| Deadline | 2 days |
| Platform | Android only |
| Status | Draft v1, 2026-12-04 |

Terms are defined in [GLOSSARY.md](../GLOSSARY.md). Work plans: [plan-backend.md](plan-backend.md), [plan-frontend.md](plan-frontend.md). Shared interface: [contract.md](contract.md).

## 1. Problem
People have used items they want to sell, and other people want them cheaper. This project is a small mobile marketplace in the style of eBay or Facebook Marketplace: anyone can list an item, and anyone else can buy it. It is a class project. The core flows have to work end to end on real Supabase data. Everything else can be mock data or left out.

## 2. Goals
1. A Customer can sign in with Google, list an item with a photo, and buy someone else's item using a fake card.
2. Access rules are enforced **on the server** (Supabase RLS), not only by hiding buttons in the UI.
3. Browsing works offline from a local SQLite cache, and the Cart lives in SQLite.
4. An Admin can moderate: remove Listings, view all Orders, and ban Customers.

## 3. Non-goals
See "Out of scope" in the glossary. Also: email/password login, a web admin dashboard, Listing editing (a Seller removes the Listing and posts a new one), and price filters or sorting.

## 4. Users and roles

| Role | How you get it | Can do |
|---|---|---|
| Customer | First Google sign-in | Browse, sell, buy, review Sellers, manage own Addresses and Profile |
| Admin | `role = 'admin'` set by hand in the database | Everything a Customer can read, plus remove any Listing, see all Orders, ban or unban Customers |

### RBAC matrix (enforced by RLS — see [ADR-0001](adr/0001-rbac-enforced-by-rls.md))

| Resource | Customer | Admin |
|---|---|---|
| Profiles | read all; update own `display_name` only | read all; ban/unban via `admin_set_banned` RPC |
| Listings | read all; create own (if not banned); set own Active → Removed | read all; set any to Removed |
| Addresses | full CRUD on own only | no access (not needed) |
| Orders / Order Items | create only through the `checkout` RPC; read own as Buyer; Sellers read Order Items of their Listings | read all |
| Reviews | read all; create one per own Order Item, about that item's Seller | read all |
| Listing photos (Storage) | upload into own folder; public read | same |

## 5. User stories
The IDs are used in both plans.

**Auth**
- **A1** As a visitor, I sign in with Google. My first sign-in creates my Profile (that is my Sign-up).
- **A2** As a Customer, I sign out. My Cart on this device is cleared.
- **A3** As a Banned Customer, I see "Your account is suspended" and I am signed out.

**Browse**
- **B1** I see Active Listings, newest first, with photo, title, price and Condition.
- **B2** I search by title.
- **B3** I filter by one Category.
- **B4** I open a Listing and see its photo, description, Category, Condition, and the Seller's name with their Seller Rating.
- **B5** When offline, I still see the last Listings I loaded, with an "Offline — showing saved listings" banner.
- **B6** I see a "Recently viewed" row on Home.

**Sell**
- **S1** I create a Listing with a title, description, price, Category, Condition and **one** photo from the gallery or camera.
- **S2** I see my Listings with their status (Active / Sold / Removed).
- **S3** I remove one of my Active Listings.

**Cart**
- **C1** I add an Active Listing to my Cart. I can't add my own Listing, and adding the same one twice does nothing.
- **C2** I view my Cart, remove items, and see the total.
- **C3** My Cart is still there after restarting the app.
- **C4** Items that are no longer Active are labelled "No longer available" and left out of the total.

**Checkout**
- **K1** I pick one of my saved Addresses. The default is pre-selected. If I have none, I'm sent to add one.
- **K2** I enter a card number, expiry and CVV. Only the format is checked: 16 digits, MM/YY not in the past, 3-digit CVV.
- **K3** I place the Order. It becomes Paid, its Listings become Sold, my Cart is emptied, and I see the confirmation.
- **K4** If another Buyer got an item first, I see "Some items are no longer available". Those items leave my Cart and nothing is charged.

**Orders**
- **O1** I see my Orders, newest first.
- **O2** I open an Order and see its Order Items, total, Shipping Address and "Visa •••• 4242".

**Addresses**
- **D1** I add, edit and delete Addresses.
- **D2** I set one Address as my default.

**Reviews**
- **R1** I open a Seller's profile and see their Seller Rating, Reviews and Active Listings.
- **R2** From one of my Orders, I review the Seller of an Order Item, once per Order Item.

**Profile**
- **P1** I see my Profile with entries for My Listings, My Orders, My Addresses and Reviews about me.
- **P2** I edit my display name.

**Admin** (shown only when role = admin)
- **M1** I see all Listings and can remove any Active one.
- **M2** I see all Orders.
- **M3** I see all Customers and can ban or unban them.

## 6. Functional rules
- A Listing has no quantity. Buying it makes it Sold forever.
- Checkout is **all or nothing**: if any Cart item is unavailable, nothing is bought ([ADR-0002](adr/0002-checkout-as-single-rpc.md)).
- The price charged is the price in the database at Checkout, not the price saved in the Cart.
- An Order copies the Shipping Address and the item title, price and photo, so later edits don't change past Orders.
- The full card number and the CVV never leave the device. Only the brand and last 4 digits are sent.
- Seed data: 5 fake Sellers, about 18 Listings across all Categories, and about 15 fake Reviews.

## 7. Non-functional
- Android emulator or phone, Flutter stable, Material 3.
- Secrets are passed with `--dart-define-from-file=env.json`, which is git-ignored.
- Every screen has loading, empty and error states (a simple text and a retry button is enough).

## 8. Milestones
| When | Milestone |
|---|---|
| Day 1, hour 1 | Both: Flutter project created, packages added, `contract.md` code committed (models, repository interfaces, provider switch) |
| Day 1, end | Supabase fully set up and seeded. Real sign-in and browse work. All Day-1 screens work on fakes |
| Day 2, midday | All real repositories done. Frontend switches to `FAKE=false` |
| Day 2, end | Demo script below passes on a device. APK built |

## 9. Demo script (acceptance test)
1. Sign in with Google account **A** and set a display name (A1, P2).
2. Browse, search "lamp", filter Furniture, open a Listing and see the Seller Rating (B1–B4).
3. Add 2 items from different Sellers to the Cart. Kill and reopen the app: the Cart is still there (C1–C3).
4. Add an Address and check out with `4242 4242 4242 4242`, `12/29`, `123` → Order is Paid (D1, K1–K3, O2).
5. Review one of the Sellers from that Order (R2) and see it on the Seller's profile (R1).
6. Create a Listing with a photo (S1). Sign in as account **B** and see it.
7. Race test: A and B both put the same Listing in their Carts. A checks out, then B gets "no longer available" (K4).
8. Turn on airplane mode: Home shows saved Listings with the offline banner (B5).
9. Sign in as the Admin: remove a Listing, view all Orders, ban B. B is signed out on next launch (M1–M3, A3).

## 10. Open items
- Currency symbol: one constant in `lib/core/format.dart`. The seed prices are plain numbers.
