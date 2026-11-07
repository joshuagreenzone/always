# Mobile compatibility for 3-for-100 pricing

The rider API uses the saved order-item total and promo snapshot. For the configured 3-for-100 offer, the first three bottles cost PHP 100 once and each extra bottle uses `PromoExcessUnitPrice`. Existing snapshots with a null extra price retain repeating bundles; single-bottle promos retain their saved unit offer.

Apply `syawla_api/migrations/20261106_promo_excess_price.sql` once on each target database before deploying the updated API. The migration is already applied to the shared local development database. The CodeIgniter-hosted `/mobile/` API has the corresponding migration and billing logic in the web project. Deploy the API actually selected by `SYAWLA_API_BASE_URL`.

The Flutter `OrderItemDetails` and `AssignedOrderItem` models read API `ItemTotal` first, with `TotalAmount` and regular-price fallbacks for older responses. Rebuild the app to include this display correction.

Regression commands:

- `flutter analyze --no-pub`
- `flutter test`
- `php syawla_api/tests/promo_payment_billing_test.php`
- `php syawla_api/tests/bottle_condition_test.php`
- `php syawla_api/tests/bottle_cycle_test.php`
- `php syawla_api/tests/delivery_validation_test.php`
- `php syawla_api/tests/pickup_reconciliation_test.php`
- `php syawla_api/tests/unassigned_pickup_test.php`
- `php syawla_api/tests/edited_order_delivery_test.php`

The PHP database fixtures roll back. Device interaction and release deployment are separate from these automated checks.
