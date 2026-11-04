# Initially unregistered rider bottles

Apply `20261103_rider_unregistered_bottles.sql` before deploying the API.
Load, delivery, pickup and unload accept missing QR values, including company
codes such as `RG-1234`. The rider chooses the bottle type. Existing skipped-step
reasons and custody/duplicate checks still apply. Preview and discarded scans
do not create records; successful confirmation saves everything atomically.

`unregistered_qrs` permanently identifies bottles first encountered through
scanning. A shared `bottles` identity is necessary for the existing delivery,
payment, vehicle and scan-history foreign keys. This does not require prior
station registration. Existing registered bottles are not marked by scanning.

For an unknown pickup QR, select its assigned order before scanning. Confirmation
resolves one outstanding delivered bottle of the same type. The pickup event's
BottleID identifies the actual returned bottle and ODTID identifies the original
delivery slot; the original delivery record stays unchanged. Returns cannot
exceed the outstanding quantity, and registered bottles still require their
own delivery match.

Find initially unregistered bottles and all their scan history with:

```sql
SELECT u.QrValue, u.FirstSavedBy, u.FirstSavedAt,
       e.EventType, e.AccID, e.ScanDateTime, e.OrderID, e.DeliveryID,
       e.Latitude, e.Longitude
FROM unregistered_qrs u
LEFT JOIN bottle_scan_event e ON e.BottleID = u.BottleID
ORDER BY u.FirstSavedAt DESC, e.ScanDateTime, e.ScanEventID;
```
