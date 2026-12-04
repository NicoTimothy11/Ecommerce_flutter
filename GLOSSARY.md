# Glossary

Second-hand marketplace where customers buy and sell used items to each other.

## People

**Customer** — Anyone who signs in. A Customer can be a Buyer and a Seller at the same time.

**Sign-up** — A Customer's first Google sign-in, which creates their Profile. There is no separate sign-up form.

**Profile** — A Customer's public identity: display name and avatar.

**Buyer** — The Customer who is buying a Listing, or who has paid for one.

**Seller** — The Customer who owns a Listing. This is not a separate role.

**Admin** — A user who moderates the marketplace. An Admin does not buy or sell.

**Role** — Either `customer` or `admin`. It decides what a user is allowed to do.

**Banned** — A Customer an Admin has blocked. They cannot use the app.

## Selling

**Listing** — One used item that a Seller posts for sale. A Listing is unique and has no quantity.

**Listing Status** — One of:
- `Active`: visible and can be bought
- `Sold`: a Buyer has paid for it
- `Removed`: taken down by the Seller or an Admin

**Category** — One of a fixed set of Listing groups: Electronics, Clothing, Furniture, Books, Sports, Other.

**Condition** — How worn the item is: Like new, Good, Fair.

## Buying

**Cart** — The Listings a Buyer wants to purchase. It lives on the device.

**Checkout** — Turns the Cart into an Order. It needs a network connection.

**Order** — A purchase of one or more Listings, which can be from different Sellers. Its status is `Paid` as soon as Checkout succeeds.

**Order Item** — One Listing inside an Order. It keeps a copy of the Listing's title, price and photo at the moment of purchase.

**Address** — A delivery place a Customer saves. A Customer can have several, and one of them is the default.

**Shipping Address** — A copy of an Address saved on an Order. It does not change if the Address is edited later.

**Payment Card** — Card details typed in at Checkout. Only the format is checked. The Order keeps only the brand and the last 4 digits.

## Reputation

**Review** — A Buyer's 1–5 star rating and comment about a **Seller** (not about a Listing). A Buyer can leave one Review per Order Item. Seeded Reviews have no Order Item.

**Seller Rating** — The average and the count of a Seller's Reviews.

## Out of scope
Chat, bidding, offers, shipping tracking, order statuses after Paid, refunds, push notifications, real payments, several photos per Listing, iOS.
