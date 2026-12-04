# Account delivery scanning

Assigned Deliveries opens the scanner for the selected customer account. The
scanner's capacity is the sum of the remaining quantities on that rider's active
orders. After scanning, the server allocates each bottle by type to the oldest
order with remaining capacity (`OrderDateTime`, then `OrderID`).

The review screen shows all affected orders, bottles for this visit, remaining
quantities, delivery fees and amounts due. Payment entry comes before customer
acknowledgement. All deliveries save in one transaction; each order's payment
is recorded afterwards. If a payment fails, delivery remains saved and the rider
can retry payment against the updated balance without resubmitting bottles.

Incomplete orders remain assigned until all ordered quantities are delivered.
Each visit adds only new bottle transactions and an acknowledgement. Billing
uses cumulative delivered quantities and charges the saved delivery fee once.

## Active backend

The configured backend is `C:\laragon\www\always-system`. Its changed files are:

- `app/Controllers/MobileApiController.php`
- `app/syawla_mobile_api/api/rider/account_delivery.php` (new POST endpoint)
- `app/syawla_mobile_api/api/rider/complete_delivery.php`
- `app/syawla_mobile_api/api/rider/get_assigned_orders.php`
- `app/syawla_mobile_api/api/rider/get_order_details.php`
- `app/syawla_mobile_api/services/account_delivery.php`
- `app/syawla_mobile_api/services/delivery_completion.php`

Deploy these backend changes with the Flutter changes. No additional schema
migration is needed beyond the existing delivery-fee schema. This work targets
the active CodeIgniter backend, not the separate legacy `syawla_api/` copy in
the Flutter repository.

The account endpoint accepts `action: preview` or `action: complete`. Preview
validates the allocation and calculates exact billing in a transaction that is
rolled back. Completion recomputes and compares the preview snapshot before
writing; stale orders require another review. It accepts per-order
`acknowledgements` and `incompleteReasons` and ignores client-supplied bottle
types for registered bottles.

## Verification

From the backend directory, run:

```powershell
php app/syawla_mobile_api/tests/account_delivery_test.php
```

Fixtures are rolled back. This covers the 3 Round + 2 Slim older order and
5 Round newer order example, partial redelivery, preview rollback, batch failure
rollback, wrong-rider access, duplicate/replayed bottles, previous payments and
delivery fees charged once. Flutter tests cover account-to-scanner navigation,
the review screen, payment limits and existing scanning workflows. Device camera
and end-to-end payment checks still need a running development API.
