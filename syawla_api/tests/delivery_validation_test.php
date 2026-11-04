<?php
require_once __DIR__ . '/../services/delivery_validation.php';
$items = [
    ['bottleTypeId' => 1, 'bottleType' => 'Round', 'remaining' => 2],
    ['bottleTypeId' => 1, 'bottleType' => 'Round', 'remaining' => 1],
    ['bottleTypeId' => 2, 'bottleType' => 'Slim', 'remaining' => 0],
];
$wrong = deliveryBottleTypeError('EXTERNAL-1', 3, 'Other', $items);
$excess = deliveryBottleTypeError('SG-0001', 2, 'Slim', $items);
foreach ([
    str_contains($wrong, 'Wrong bottle type.'),
    str_contains($wrong, 'EXTERNAL-1 is Other'),
    str_contains($wrong, 'Still needed: 3 Round.'),
    str_contains($excess, 'Too many Slim bottles.'),
    str_contains($excess, 'Remove bottle SG-0001.'),
    !str_contains($excess, 'Wrong bottle type.'),
] as $valid) if (!$valid) throw new RuntimeException('Delivery validation message regression.');
echo "Wrong type and excess type quantity messages passed.\n";
