ALTER TABLE promos ADD COLUMN ExcessUnitPrice DECIMAL(12,2) NULL;
ALTER TABLE order_items ADD COLUMN PromoExcessUnitPrice DECIMAL(12,2) NULL;
-- Existing order snapshots retain their original pricing rule.
UPDATE promos SET ExcessUnitPrice = 35.00 WHERE BundleQuantity = 3 AND BundlePrice = 100.00;
