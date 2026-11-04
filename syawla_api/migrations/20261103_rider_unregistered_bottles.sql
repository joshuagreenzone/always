-- Required for rider scans, including missing A/RG/SG company-format codes.
-- Safe to apply when the earlier unregistered QR migration was already run.
CREATE TABLE IF NOT EXISTS unregistered_qrs (
    UnregisteredQrID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    BottleID INT NOT NULL,
    QrValue VARCHAR(200) NOT NULL,
    FirstSavedBy INT NULL,
    FirstSavedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_unregistered_bottle (BottleID),
    UNIQUE KEY uq_unregistered_qr (QrValue)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
