# Reusable loading batches

Apply `20261201_append_load_batches.sql` after `20261028_load_trips.sql`
before deploying the updated API and app. The migration adds a per-membership
event watermark and a table for idempotent loading requests. Legacy membership
watermarks are reconstructed from recorded loading events and timestamps;
historical records with missing or inaccurate scan timestamps may require review.

The latest loading batch remains open until a member has a later delivery scan.
The app displays the recent batch list before scanning. An open batch receives
new bottles; after a delivery, the next loading save creates a new batch and
requires confirmation of any bottles still on the vehicle. The API rechecks
the snapshot and batch under locks before saving. Each save request has its own
retry key, including requests that append to an existing batch.
