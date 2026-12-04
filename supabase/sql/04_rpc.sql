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
