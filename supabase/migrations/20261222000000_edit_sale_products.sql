-- Save a corrected ticket and its inventory changes together.
create or replace function public.edit_sale(
  p_sale_id bigint,
  p_lines jsonb,
  p_original_lines jsonb,
  p_sync_stock boolean default true,
  p_cash_received numeric default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_sale public.sales%rowtype;
  v_item public.sale_items%rowtype;
  v_product public.products%rowtype;
  v_line jsonb;
  v_id bigint;
  v_product_id bigint;
  v_qty integer;
  v_unit text;
  v_size integer;
  v_price numeric;
  v_subtotal numeric := 0;
  v_discount numeric;
  v_total numeric;
  v_cash numeric;
  v_deltas jsonb := '{}'::jsonb;
  v_delta integer;
  v_entry record;
  v_seen bigint[] := '{}';
begin
  if not exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role in ('admin', 'staff')
  ) then
    raise exception 'Only signed-in shop users can edit sales.' using errcode = '42501';
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array'
     or jsonb_array_length(p_lines) = 0
     or jsonb_typeof(p_original_lines) is distinct from 'array' then
    raise exception 'A sale must contain at least one product.';
  end if;

  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found then
    raise exception 'Sale % was not found.', p_sale_id;
  end if;

  -- Reject stale edits, including lines added or removed by another terminal.
  perform 1 from public.sale_items where sale_id = p_sale_id for update;
  if (select count(*) from public.sale_items where sale_id = p_sale_id)
       <> jsonb_array_length(p_original_lines)
     or exists (
       select 1 from public.sale_items i
       where i.sale_id = p_sale_id and not exists (
         select 1 from jsonb_to_recordset(p_original_lines) as o(id bigint, quantity integer)
         where o.id = i.id and o.quantity = i.quantity
       )
     ) then
    raise exception 'This sale changed on another terminal. Reopen it and try again.';
  end if;

  -- Acquire product locks in a consistent order across concurrent edits.
  perform 1 from public.products
  where id in (
    select product_id from public.sale_items where sale_id = p_sale_id
    union
    select (value ->> 'product_id')::bigint from jsonb_array_elements(p_lines)
  )
  order by id for update;

  -- Start with the stock committed by the original ticket.
  for v_item in select * from public.sale_items where sale_id = p_sale_id loop
    if v_item.product_id is not null then
      v_product_id := v_item.product_id;
      v_delta := coalesce((v_deltas ->> v_product_id::text)::integer, 0)
                 - v_item.total_pieces_deducted;
      v_deltas := jsonb_set(v_deltas, array[v_product_id::text], to_jsonb(v_delta));
    end if;
  end loop;

  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_id := (v_line ->> 'sale_item_id')::bigint;
    v_product_id := (v_line ->> 'product_id')::bigint;
    v_qty := (v_line ->> 'quantity')::integer;
    v_unit := v_line ->> 'unit_type';
    if v_qty is null or v_qty < 1 or v_unit is null or v_unit not in ('piece', 'pack') then
      raise exception 'Invalid quantity or unit.';
    end if;

    if v_id is not null then
      if v_id = any(v_seen) then raise exception 'Duplicate sale item.'; end if;
      v_seen := array_append(v_seen, v_id);
      select * into v_item from public.sale_items where id = v_id and sale_id = p_sale_id;
      if not found then raise exception 'Sale item was not found.'; end if;
      if v_item.product_id is distinct from v_product_id or v_item.unit_type <> v_unit then
        raise exception 'An existing sale item cannot change product or unit.';
      end if;
      v_size := v_item.pieces_per_unit;
      v_price := v_item.unit_price;
      update public.sale_items
      set quantity = v_qty, total_pieces_deducted = v_qty * v_size
      where id = v_id;
    else
      select * into v_product from public.products where id = v_product_id for update;
      if not found then raise exception 'Product was not found.'; end if;
      if v_product.archived <> 0 then raise exception 'Product is archived.'; end if;
      if v_unit = 'pack' and (v_product.has_pack <> 1 or v_product.pack_size < 1) then
        raise exception 'Pack selling is unavailable for %.', v_product.name;
      end if;
      v_size := case when v_unit = 'pack' then v_product.pack_size else 1 end;
      v_price := case when v_unit = 'pack' then v_product.pack_price else v_product.selling_price end;
      insert into public.sale_items (
        sale_id, product_id, product_name, category, price, cost, unit_price,
        quantity, unit_type, pieces_per_unit, total_pieces_deducted
      ) values (
        p_sale_id, v_product_id, v_product.name, v_product.category, v_price,
        v_product.cost_price, v_price, v_qty, v_unit, v_size, v_qty * v_size
      );
    end if;
    if v_product_id is not null then
      v_delta := coalesce((v_deltas ->> v_product_id::text)::integer, 0) + v_qty * v_size;
      v_deltas := jsonb_set(v_deltas, array[v_product_id::text], to_jsonb(v_delta));
    end if;
    v_subtotal := v_subtotal + v_price * v_qty;
  end loop;

  -- Delete only removed original rows. Newly inserted rows are retained.
  delete from public.sale_items i
  where i.sale_id = p_sale_id and not (i.id = any(v_seen))
    and i.id in (
      select o.id from jsonb_to_recordset(p_original_lines) as o(id bigint)
    );
  if p_sync_stock then
    for v_entry in select key, value from jsonb_each_text(v_deltas) order by key::bigint loop
      v_delta := v_entry.value::integer;
      if v_delta <> 0 then
        select * into v_product from public.products where id = v_entry.key::bigint for update;
        if not found then raise exception 'Product was not found.'; end if;
        if v_delta > v_product.stock_quantity then
          raise exception 'Not enough stock for %.', v_product.name;
        end if;
        update public.products set stock_quantity = stock_quantity - v_delta where id = v_product.id;
      end if;
    end loop;
  end if;

  v_discount := least(greatest(v_sale.discount_amount, 0), v_subtotal);
  v_total := v_subtotal - v_discount;
  v_cash := case when v_sale.payment_method = 'cash'
    then coalesce(p_cash_received, v_sale.cash_received) else v_total end;
  if v_cash < v_total then
    raise exception 'Cash received must cover the updated total.';
  end if;
  update public.sales set
    subtotal = v_subtotal,
    discount_amount = v_discount,
    total_amount = v_total,
    cash_received = v_cash,
    change_given = greatest(v_cash - v_total, 0)
  where id = p_sale_id;
end;
$$;

revoke all on function public.edit_sale(bigint, jsonb, jsonb, boolean, numeric) from public;
revoke all on function public.edit_sale(bigint, jsonb, jsonb, boolean, numeric) from anon;
grant execute on function public.edit_sale(bigint, jsonb, jsonb, boolean, numeric) to authenticated;
