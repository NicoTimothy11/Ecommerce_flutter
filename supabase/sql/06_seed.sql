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
