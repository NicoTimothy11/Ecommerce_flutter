# ADR-0002: Checkout is one Postgres function, all or nothing

Status: accepted — 2026-12-04

## Context
Each Listing is one item. If the app did Checkout as separate client calls (insert the Order, insert the Order Items, mark the Listings Sold), two Buyers could both buy the same item, or a failure halfway would leave an Order that was paid but has no items.

## Decision
`public.checkout(listing_ids, address_id, card_brand, card_last4)` is a `security definer` plpgsql function. It locks the Listings (`FOR UPDATE`), checks that every one is Active and not the Buyer's own, then inserts the Order and its Order Items and marks the Listings Sold, all in one transaction. If any item is not available, it raises `'unavailable'` and nothing is written. Clients have no INSERT policy on `orders` or `order_items`.

## Consequences
- A double sale can't happen, and a unique index on `order_items.listing_id` backs this up.
- The Cart can't do partial Checkout. The app removes the unavailable items and the Buyer retries.
