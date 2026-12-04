# Frontend plan — Flutter screens

You own: `lib/app.dart` (the `App` widget that `main.dart` runs), `lib/router.dart`, `lib/core/format.dart`, `lib/data/fake/fakes.dart`, and everything in `lib/features/`.
Read first: [PRD](PRD.md) (the story IDs below come from there), [contract](contract.md), [GLOSSARY](../GLOSSARY.md).

Rule: build only against the interfaces in `contract.md`, through `providers.dart`. Never import anything from `lib/data/supabase/` in a screen. When BE hands off, you only change the `FAKE` flag.

## Timeline
| Slot | Task |
|---|---|
| Day 1, hour 0–1 | With BE: project, packages, contract code (§0) |
| Day 1, hour 1–2 | Fakes + mock data, app shell, router (§1, §2) |
| Day 1, hour 2–8 | Login, Home/browse, Listing detail, Sell, Cart (§3–§7) |
| Day 1, end | **Handoff 1**: try sign-in, browse, sell and cart with `FAKE=false` |
| Day 2, hour 0–3 | Checkout, Orders, Addresses, Profile, Seller page and Reviews, Admin (§8–§13) |
| Day 2, hour 3 | **Handoff 2**: switch everything to `FAKE=false` |
| Day 2, hour 3–8 | Run the PRD demo script with BE, polish empty/error states, APK |

## Rules for every screen
- Load data with a Riverpod `FutureProvider` (or `FutureProvider.family` for an id) that calls the repository. Render with `AsyncValue.when(data:, loading:, error:)`.
- **Loading** = a centered `CircularProgressIndicator`. **Error** = the message plus a "Retry" button that calls `ref.invalidate(theProvider)`. **Empty** = one line of text explaining what's missing (e.g. "Your cart is empty").
- After a write (add to cart, create a Listing, place an Order, …), `ref.invalidate` every provider whose data changed.
- Show money with `formatMoney(double)` from `core/format.dart`, which holds the one currency-symbol constant.
- Material 3, with the default `ThemeData(colorSchemeSeed: ...)`. No custom design system.

---

## §0 Hour 1 together
- [ ] Same checklist as backend §0. You add `lib/data/fake/` and `lib/features/` to the skeleton.

## §1 Fakes (`lib/data/fake/fakes.dart`)
- [ ] Name the classes exactly `FakeAuthRepository`, `FakeListingRepository`, `FakeCartRepository`, `FakeAddressRepository`, `FakeOrderRepository`, `FakeReviewRepository` and `FakeAdminRepository`, because BE's `providers.dart` imports them by those names.
- [ ] Use `models.dart` and `repositories.dart` exactly as BE pasted them in hour 1 (backend plan §0). The category enum is `ListingCategory`, because Flutter already has a `Category` class.
- [ ] Write a temporary `lib/data/providers.dart` that has `const useFakes = true;` and the same 7 provider names as contract.md, each returning its fake. BE replaces this file at Handoff 1.
- [ ] One fake class per interface, all holding data in memory (`List` fields) and adding `await Future.delayed(const Duration(milliseconds: 300))` so loading states show up.
- [ ] Mock data: about 10 Listings across every Category, 3 Sellers, a few Reviews, and one signed-in fake Profile (`id: 'me'`). Make the Role switchable with a constant so you can build the Admin screens.
- [ ] The fakes must follow the same rules as the real backend, so the UI is tested honestly:
  - `FakeOrderRepository.checkout` throws `ListingsUnavailableException` if any id isn't Active, and otherwise marks those Listings Sold.
  - `FakeListingRepository.browse` filters by text and category, Active only, newest first.
  - `FakeCartRepository.add` ignores duplicates.

## §2 App shell + router (`lib/router.dart`)
- [ ] `profileProvider = StreamProvider((ref) => ref.watch(authRepoProvider).watchProfile())`.
- [ ] Routes (go_router):

| Path | Screen | Stories |
|---|---|---|
| `/login` | LoginScreen | A1 |
| `/` | HomeScreen (tab) | B1–B3, B5, B6 |
| `/listing/:id` | ListingDetailScreen | B4, C1 |
| `/sell` | SellScreen | S1 |
| `/cart` | CartScreen (tab) | C2–C4 |
| `/checkout` | CheckoutScreen | K1–K4 |
| `/orders` | OrdersScreen | O1 |
| `/orders/:id` | OrderDetailScreen | O2, R2 |
| `/profile` | ProfileScreen (tab) | P1, P2, S2, S3 |
| `/addresses` | AddressesScreen | D1, D2 |
| `/addresses/edit` | AddressFormScreen (`extra: Address?`) | D1 |
| `/seller/:id` | SellerScreen | R1 |
| `/admin` | AdminScreen (tab, Admin only) | M1–M3 |

- [ ] Bottom navigation (`StatefulShellRoute.indexedStack`): Home, Sell, Cart, Profile, plus Admin **only when** `profile.role == Role.admin`.
- [ ] `redirect`, recalculated whenever `profileProvider` changes (pass a `refreshListenable` or rebuild the router from a provider):
  - Profile still loading → stay where you are.
  - Profile is null and the path isn't `/login` → `/login`.
  - Signed in and the path is `/login` → `/`.
  - The path starts with `/admin` and the user isn't an Admin → `/`. (This only tidies the UI. The server enforces the real rule; see ADR-0001.)
- [ ] If `profile.isBanned`: show a dialog saying "Your account is suspended", then call `signOut()` (A3).

## §3 Login (A1)
- [ ] App name, a short tagline, and one "Continue with Google" button that calls `authRepo.signInWithGoogle()`.
- [ ] While waiting, show a spinner on the button. If it throws, show a SnackBar. On success the router redirects by itself; don't navigate manually.

## §4 Home (B1–B3, B5, B6)
- [ ] A search field at the top. Search after the user stops typing for 400 ms, or when they press Enter.
- [ ] A row of category `ChoiceChip`s: "All" plus the 6 Categories. Only one can be selected.
- [ ] `browseProvider = FutureProvider.family<BrowseResult, (String, ListingCategory?)>`.
- [ ] If `fromCache` is true: a banner saying "Offline — showing saved listings".
- [ ] A "Recently viewed" horizontal row from `listingRepo.recentlyViewed()`. Hide it when empty.
- [ ] A 2-column grid of `ListingCard`s (photo, title, price, a Condition chip). Tapping one opens `/listing/:id`.
- [ ] Pull to refresh.
- [ ] Empty state: "No listings match".

## §5 Listing detail (B4, C1)
- [ ] Call `markViewed(listing)` once, when the Listing loads.
- [ ] Show: a big photo (or a placeholder icon if there is no `imageUrl`), title, price, Condition, Category, description.
- [ ] A Seller tile with avatar, name and "★ 4.5 (12)" from `reviewRepo.ratingFor`. Tapping it opens `/seller/:id`.
- [ ] The button at the bottom depends on the Listing:
  - Your own Listing → no button. Show "This is your listing".
  - Not Active → a disabled "No longer available".
  - Already in the Cart → "In cart", which opens `/cart`.
  - Otherwise → "Add to cart" (C1). Show a SnackBar and invalidate the cart provider.

## §6 Sell (S1)
- [ ] A form: title (3–80 characters), description (up to 2000), price (a number greater than 0), Category dropdown, Condition segmented button, and a photo picker.
- [ ] Photo: `ImagePicker().pickImage(source: gallery or camera, maxWidth: 1200, imageQuality: 70)`. Show a thumbnail. One photo only.
- [ ] Submit → `listingRepo.create(NewListing(...))` with a spinner and the button disabled. On success, invalidate the browse and my-listings providers and open the new Listing. Catch `BannedException` and show "Your account is suspended".

## §7 Cart (C2–C4)
- [ ] Load `cartRepo.items()`, then call `listingRepo.byIds(ids)` to learn each item's current status. If the call fails (offline), show the items without status checks.
- [ ] Each row: thumbnail, title, price, and a remove button. Items that aren't Active get a grey "No longer available" label and don't count in the total (C4).
- [ ] The total uses Active items only. The "Checkout" button is disabled when there are no Active items, and it opens `/checkout` with the list of Active ids.

## §8 Checkout (K1–K4)
- [ ] Address section: load `addressRepo.mine()` and pre-select the default. If there are none, show an "Add an address" button that goes to `/addresses/edit` and reloads on return.
- [ ] Card section: three `TextFormField`s using `cardNumberError`, `expiryError` and `cvvError` from `core/card.dart` as validators. Show the brand next to the number as the user types (`cardBrand`). Use numeric keyboards.
- [ ] An order summary with the items and the total.
- [ ] "Place order" → `orderRepo.checkout(...)`:
  - Success → `cartRepo.removeMany(ids)`, invalidate the cart/orders/browse providers, then `context.go('/orders/<newId>')` with a SnackBar saying "Order placed".
  - `ListingsUnavailableException` → a dialog saying "Some items are no longer available. They were removed from your cart." Then reload the Cart, remove the items that aren't Active, and go back to `/cart` (K4).
  - `NoAddressException` → a SnackBar saying "Please pick an address".
- [ ] **Never** log or store the card fields. They live only in the form controllers, which are disposed with the screen.

## §9 Orders (O1, O2, R2)
- [ ] A list of `orderRepo.mine()`: date, item count, total. Tapping one opens the detail.
- [ ] The detail shows the Order Items (thumbnail, title, price), the Shipping Address, "Visa •••• 4242", and the total.
- [ ] Each Order Item has a "Review seller" button when `!item.reviewed`. It opens a bottom sheet with 5 tappable stars and a comment field (up to 500 characters) → `reviewRepo.submit(...)`, then invalidate the order. If it's already reviewed, show "Reviewed ✓".

## §10 Addresses (D1, D2)
- [ ] A list with the label, recipient and one-line address. The default one gets a "Default" chip.
- [ ] Each row has a menu: Edit, Set as default, Delete (with a confirm dialog).
- [ ] The form fields are label, recipient name, phone, street, city and postal code, all required. Save → `addressRepo.save(...)`, then pop with `true` so the caller reloads.

## §11 Profile (P1, P2, S2, S3)
- [ ] The header shows the avatar and display name, with an edit icon that opens a dialog → `updateDisplayName`, then `ref.invalidate(profileProvider)`.
- [ ] Tiles: My Listings, My Orders (`/orders`), My Addresses (`/addresses`), Reviews about me (`/seller/<myId>`), Sign out.
- [ ] **My Listings** (a section or its own sub-screen): `bySeller(myId, activeOnly: false)`, with a status chip on each. Active ones have a "Remove" action with a confirm dialog → `listingRepo.remove(id)` (S3).
- [ ] Sign out → `authRepo.signOut()`. The router sends the user to `/login`.

## §12 Seller page (R1)
- [ ] A header with avatar, name and "★ 4.5 (12 reviews)".
- [ ] Two tabs: **Listings** (`bySeller(id)`, Active only) and **Reviews** (`forSeller(id)`: stars, comment, reviewer name, date).

## §13 Admin (M1–M3)
A screen with 3 tabs. It is visible only to Admins.
- [ ] **Listings**: `adminRepo.allListings()` with a status chip on each. Active ones have "Remove" with a confirm dialog → `listingRepo.remove(id)`.
- [ ] **Orders**: `adminRepo.allOrders()` showing date, buyer id (shortened), item count and total. Tapping one opens the Order detail screen in read-only mode (no review buttons).
- [ ] **Users**: `adminRepo.allProfiles()` with avatar, name and role. Customers get a Ban/Unban switch → `setBanned`. Admins get no switch.

## §14 Handoff checks (with BE)
- [ ] Handoff 1: `flutter run --dart-define=FAKE=false --dart-define-from-file=env.json`. Login, Home, Detail, Sell with a photo, and Cart all work on real data.
- [ ] Handoff 2: everything works on real data. Run the whole PRD §9 demo script, including the two-phone race (step 7) and airplane mode (step 8).
- [ ] Final: check every screen's empty, error and loading states once, then build the APK with BE.

## Skip unless everything above is done
Animations, dark mode, Hero transitions, image zoom, a splash screen, pagination.
