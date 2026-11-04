<?php

function deliveryBottleTypeError(string $number, int $typeId, string $type, array $items): string
{
    $orderedType = false;
    $remaining = [];
    foreach ($items as $item) {
        if ((int) $item['bottleTypeId'] === $typeId) $orderedType = true;
        if ((int) $item['remaining'] > 0) {
            $label = $item['bottleType'];
            $remaining[$label] = ($remaining[$label] ?? 0) + (int) $item['remaining'];
        }
    }
    $needed = [];
    foreach ($remaining as $label => $count) $needed[] = "$count $label";
    $next = $needed ? ' Still needed: ' . implode(', ', $needed) . '.' : '';
    return $orderedType
        ? "Too many $type bottles. The required quantity for this type is already filled. Remove bottle $number.$next"
        : "Wrong bottle type. Bottle $number is $type, but this order does not require that type.$next";
}
