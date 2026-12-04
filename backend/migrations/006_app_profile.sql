-- A verified app device can edit only its own public business profile.
grant update (shop_name, owner_name, phone, address, gstin, upi_id,
  invoice_footer, invoice_terms, updated_at) on shops to tentbook_api;

create policy shops_tenant_update on shops for update to tentbook_api
  using (id = nullif(current_setting('tentbook.shop_id', true), '')::uuid and deleted_at is null)
  with check (id = nullif(current_setting('tentbook.shop_id', true), '')::uuid and deleted_at is null);
