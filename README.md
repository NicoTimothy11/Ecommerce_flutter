# Second-hand marketplace

A mobile marketplace where people sell used items to each other and buy from each other, built with Flutter and Supabase. It is my final project for Mobile Programming 2.

Developer: Nico Timothy Babaylan

The app targets Android. Sign-in, listings, orders, reviews and photos all run against a real Supabase backend. A built-in demo mode runs the whole app on seeded fake data, so it works without any setup.

## Features

- Sign in with Google, or create an account with an email and password. No email confirmation step.
- Browse active listings, newest first. Search by title and filter by category.
- Browse offline. The last loaded listings are cached in SQLite and shown with an "Offline" banner.
- A "Recently viewed" row on Home.
- Sell an item with a title, description, price, category, condition and one photo from the gallery or camera.
- A cart stored in SQLite on the device.
- Checkout with a fake card. Only the card brand and the last four digits leave the phone. The order is created by one database function, so a listing cannot be sold twice.
- Saved addresses, order history and order details.
- Seller ratings and reviews. A buyer can review the seller of an item they bought.
- Seller profile pages and a "My listings" section where you can remove your own listings.
- Admin tools to remove any listing, view all orders and ban users.

Access rules are enforced by Postgres row level security, not only by hiding buttons in the app. See [ADR 0001](docs/adr/0001-rbac-enforced-by-rls.md).

## Tech stack

| Area | Choice |
|---|---|
| App | Flutter, Dart 3.14 |
| State management | Riverpod |
| Navigation | go_router with a bottom navigation shell |
| Backend | Supabase (Auth, Postgres, Storage) |
| Local storage | sqflite (cart and listing cache) |
| Images | image_picker |

## Project structure

```
lib/
  core/        card validation and money formatting
  data/        models, repository interfaces, providers
    supabase/  real repositories
    fake/      in-memory repositories and seed data (demo mode)
    local/     SQLite cart and listing cache
  features/    one folder per screen group (auth, home, listing, sell, cart,
               checkout, orders, addresses, profile, seller, admin)
  router.dart  routes, redirects and the bottom navigation shell
supabase/sql/  database schema, policies, functions, storage and seed data
docs/          product requirements, API contract, plans and decision records
test/          widget tests
```

## Run the demo (no setup)

Demo mode is the default. It uses fake repositories with 18 seeded listings and a few reviews. Accounts and orders live in memory and reset when the app restarts.

```bash
flutter pub get
flutter run
```

Demo accounts:

| Role | Email | Password |
|---|---|---|
| Customer | demo@demo.com | demo1234 |
| Admin | admin@demo.com | admin1234 |

You can also create a new account on the login screen.

## Tests

```bash
flutter test
flutter analyze
```

The tests cover the login form, the cart, the listing detail screen, checkout and an app start smoke test.

## Known limits

- Android only.
- The card form is a demo. No payment provider is involved, and nothing is charged.
- The release build currently fails in Android lint, so APKs are built in debug mode.
- Listings cannot be edited. A seller removes a listing and posts a new one.
- There are no price filters or sorting options.

## Documentation

- [Product requirements](docs/PRD.md)
- [Glossary](GLOSSARY.md)
- [Data layer contract](docs/contract.md)
- [Backend plan](docs/plan-backend.md) and [frontend plan](docs/plan-frontend.md)
- [Decision records](docs/adr)
