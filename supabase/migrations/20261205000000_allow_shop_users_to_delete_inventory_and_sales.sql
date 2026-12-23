-- The app exposes product and sale deletion to signed-in shop users.
-- Supabase returns zero rows (without an error) when RLS has no matching
-- DELETE policy, which made these actions appear to succeed without deleting.
create policy "Shop users can delete products"
on public.products
for delete
to authenticated
using (
  exists (
    select 1
    from public.profiles
    where profiles.id = (select auth.uid())
      and profiles.role in ('admin', 'staff')
  )
);

create policy "Shop users can delete sales"
on public.sales
for delete
to authenticated
using (
  exists (
    select 1
    from public.profiles
    where profiles.id = (select auth.uid())
      and profiles.role in ('admin', 'staff')
  )
);
