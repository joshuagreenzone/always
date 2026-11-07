<?php
header('Content-Type: application/json');
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../services/payment_billing.php';
require_once __DIR__ . '/../../services/system_receipt.php';
try {
 $db=(new Database())->connect(); $id=(int)($_GET['orderId']??0); $actor=(int)($_GET['accId']??0);
 $q=$db->prepare("SELECT 1 FROM delivery WHERE OrderID=? AND AccID=? AND DeliveryStatus NOT IN ('CANCELLED','DELETED') LIMIT 1"); $q->execute([$id,$actor]);
 if (!$actor || !$q->fetchColumn()) { http_response_code(404); echo json_encode(['success'=>false,'message'=>'Receipt not found for this rider.']); exit; }
 echo json_encode(['success'=>true,'data'=>systemReceipt($db,$id)]);
} catch (Throwable $e) { http_response_code(500); echo json_encode(['success'=>false,'message'=>'Unable to load receipt.']); }
