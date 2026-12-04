<?php

require_once __DIR__ . '/../services/system_receipt.php';

$skipped = validateBottleAcknowledgement(['skipped' => true]);
if ($skipped !== ['skipped' => true, 'receiverName' => '', 'signature' => []]) {
    throw new RuntimeException('Explicit skip must not require a signature.');
}
// The normalized value is validated again when it is saved.
if (validateBottleAcknowledgement($skipped) !== $skipped) {
    throw new RuntimeException('Skipped acknowledgement must survive saving.');
}
$signed = ['receiverName' => 'Customer', 'signature' => [[[0.1, 0.1], [0.2, 0.2], [0.3, 0.3]]]];
if (validateBottleAcknowledgement($signed) !== $signed) {
    throw new RuntimeException('Signed acknowledgement must remain intact.');
}
foreach ([null, [], ['skipped' => 'true'], ['receiverName' => 'Customer', 'signature' => []]] as $invalid) {
    try {
        validateBottleAcknowledgement($invalid);
    } catch (InvalidArgumentException $expected) {
        continue;
    }
    throw new RuntimeException('Invalid acknowledgement was accepted.');
}
echo "Acknowledgement validation tests passed.\n";
