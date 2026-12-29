-- Upgrade path for databases that already applied migration 001 before the sold-listing fix.
alter table public.trike_card_listings
  drop constraint if exists trike_card_listings_quantity_check;
alter table public.trike_card_listings
  add constraint trike_card_listings_quantity_check check (quantity >= 0);
