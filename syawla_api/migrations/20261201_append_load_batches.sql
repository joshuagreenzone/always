-- Apply after 20261028_load_trips.sql. Existing trips use their most recent
-- loading event at or before the recorded trip time as the membership marker.
ALTER TABLE vehicle_bottle_scan ADD EventWatermark BIGINT UNSIGNED NOT NULL DEFAULT 0;
UPDATE vehicle_bottle_scan v JOIN vehicle_scan_batch h ON h.BatchID = v.BatchID
SET v.EventWatermark = COALESCE((SELECT MAX(e.ScanEventID) FROM bottle_scan_event e
    WHERE e.BottleID = v.BottleID AND e.EventType = 'LOAD_SCAN'
      AND e.ScanDateTime <= h.ScannedAt), 0)
WHERE h.Action = 'LOAD';
CREATE TABLE vehicle_load_request (
    AccID BIGINT UNSIGNED NOT NULL,
    RequestKey VARCHAR(64) NOT NULL,
    RequestHash CHAR(64) NOT NULL,
    SavedResult JSON NOT NULL,
    PRIMARY KEY (AccID, RequestKey)
);
