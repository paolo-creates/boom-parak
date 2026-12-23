-- Delete sale lines before the sale row to satisfy sale_items_sale_id_fkey.
-- Keep stock restoration and deletion in one transaction so a failure rolls
-- back both operations.
create or replace function public.delete_sale_and_restore_stock(
  p_sale_id bigint,
  p_restore_stock boolean default true
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not exists (
    select 1
    from public.profiles
    where profiles.id = (select auth.uid())
      and profiles.role in ('admin', 'staff')
  ) then
    raise exception 'Only signed-in shop users can delete sales.' using errcode = '42501';
  end if;

  if not exists (select 1 from public.sales where id = p_sale_id) then
    raise exception 'Sale % was not found.', p_sale_id using errcode = 'P0002';
  end if;

  if p_restore_stock then
    update public.products as products
    set stock_quantity = products.stock_quantity + line_totals.pieces
    from (
      select product_id, sum(total_pieces_deducted)::integer as pieces
      from public.sale_items
      where sale_id = p_sale_id and product_id is not null
      group by product_id
    ) as line_totals
    where products.id = line_totals.product_id;
  end if;

  delete from public.sale_items where sale_id = p_sale_id;
  delete from public.sales where id = p_sale_id;
end;
$$;

revoke all on function public.delete_sale_and_restore_stock(bigint, boolean) from public;
revoke all on function public.delete_sale_and_restore_stock(bigint, boolean) from anon;
grant execute on function public.delete_sale_and_restore_stock(bigint, boolean) to authenticated;
