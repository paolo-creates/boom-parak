-- Freebie lines retain their inventory cost and deduct stock at zero selling price.
alter table public.sale_items
  add column if not exists is_freebie boolean not null default false;

create or replace function public.checkout_sale_with_freebies(
  p_lines jsonb,
  p_discount_amount numeric,
  p_payment_method text,
  p_cash_received numeric
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_line jsonb;
  v_paid jsonb := '[]'::jsonb;
  v_free jsonb := '[]'::jsonb;
  v_product public.products%rowtype;
  v_id bigint;
  v_qty integer;
  v_unit text;
  v_size integer;
  v_price numeric;
  v_seed_total numeric := 0;
  v_result jsonb;
  v_sale_id bigint;
begin
  if not exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role in ('admin', 'staff')
  ) then
    raise exception 'Only signed-in shop users can check out.' using errcode = '42501';
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception 'The ticket is empty.';
  end if;
  if p_discount_amount is null or p_discount_amount < 0
     or p_cash_received is null or p_cash_received < 0
     or p_payment_method not in ('cash', 'other') then
    raise exception 'Invalid payment or discount.';
  end if;

  -- Lock all products in a consistent order before either checkout or freebie deductions.
  perform 1 from public.products
  where id in (select (value ->> 'product_id')::bigint from jsonb_array_elements(p_lines))
  order by id for update;

  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_id := (v_line ->> 'product_id')::bigint;
    v_qty := (v_line ->> 'quantity')::integer;
    v_unit := v_line ->> 'unit_type';
    if v_qty is null or v_qty < 1 or v_unit is null or v_unit not in ('piece', 'pack') then
      raise exception 'Invalid quantity or unit.';
    end if;
    select * into v_product from public.products where id = v_id;
    if not found or v_product.archived <> 0 then
      raise exception 'Product is unavailable.';
    end if;
    if v_unit = 'pack' and (v_product.has_pack <> 1 or v_product.pack_size < 1) then
      raise exception 'Pack selling is unavailable for %.', v_product.name;
    end if;
    v_size := case when v_unit = 'pack' then v_product.pack_size else 1 end;
    v_price := case when v_unit = 'pack' then v_product.pack_price else v_product.selling_price end;
    if coalesce((v_line ->> 'is_freebie')::boolean, false) then
      v_free := v_free || jsonb_build_array(v_line);
    else
      v_paid := v_paid || jsonb_build_array(v_line);
    end if;
    v_seed_total := v_seed_total + v_price * v_qty;
  end loop;

  if jsonb_array_length(v_paid) = 0 then
    -- Reuse the existing stock and sale creation routine for a freebie-only ticket.
    -- The temporary price is cleared within this same transaction.
    if p_discount_amount <> 0 then raise exception 'A freebie-only ticket cannot have a discount.'; end if;
    v_result := to_jsonb(public.checkout_sale(v_free, 0, p_payment_method, v_seed_total));
    v_sale_id := (v_result ->> 'sale_id')::bigint;
    update public.sale_items set price = 0, unit_price = 0, is_freebie = true
      where sale_id = v_sale_id;
    update public.sales set subtotal = 0, discount_amount = 0, total_amount = 0,
      cash_received = case when p_payment_method = 'cash' then p_cash_received else 0 end,
      change_given = case when p_payment_method = 'cash' then p_cash_received else 0 end
      where id = v_sale_id;
  else
    v_result := to_jsonb(public.checkout_sale(v_paid, p_discount_amount, p_payment_method, p_cash_received));
    v_sale_id := (v_result ->> 'sale_id')::bigint;
    for v_line in select value from jsonb_array_elements(v_free) loop
      v_id := (v_line ->> 'product_id')::bigint;
      v_qty := (v_line ->> 'quantity')::integer;
      v_unit := v_line ->> 'unit_type';
      select * into v_product from public.products where id = v_id;
      v_size := case when v_unit = 'pack' then v_product.pack_size else 1 end;
      if v_product.stock_quantity < v_qty * v_size then
        raise exception 'Not enough stock for %.', v_product.name;
      end if;
      update public.products set stock_quantity = stock_quantity - v_qty * v_size where id = v_id;
      insert into public.sale_items (
        sale_id, product_id, product_name, category, price, cost, unit_price,
        quantity, unit_type, pieces_per_unit, total_pieces_deducted, is_freebie
      ) values (
        v_sale_id, v_id, v_product.name, v_product.category, 0, v_product.cost_price, 0,
        v_qty, v_unit, v_size, v_qty * v_size, true
      );
    end loop;
  end if;
  if v_sale_id is null then raise exception 'Checkout did not return a sale ID.'; end if;
  return (
    select jsonb_build_object('sale_id', id, 'total', total_amount,
      'discount', discount_amount, 'change', change_given)
    from public.sales where id = v_sale_id
  );
end;
$$;

revoke all on function public.checkout_sale_with_freebies(jsonb, numeric, text, numeric) from public;
revoke all on function public.checkout_sale_with_freebies(jsonb, numeric, text, numeric) from anon;
grant execute on function public.checkout_sale_with_freebies(jsonb, numeric, text, numeric) to authenticated;
