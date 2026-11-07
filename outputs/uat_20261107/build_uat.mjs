import fs from 'node:fs/promises';
import {Workbook, SpreadsheetFile} from '@oai/artifact-tool';
const wb=Workbook.create();
const groups={worker:[],rider:[]};
function add(role,prefix,module,cases){cases.forEach(([scenario,expected],i)=>groups[role].push([`${prefix}-${String(i+1).padStart(4,'0')}`,module,scenario,expected,'','','Not Run']));}
for(const role of ['worker','rider']) add(role,role==='worker'?'SWAU':'RDAU','Authentication',[
['Sign in using a valid '+(role==='worker'?'station worker':'rider')+' account.','Login succeeds and the correct role dashboard is displayed.'],
['Submit login with username or password missing.','Required field validation appears; login is not submitted.'],
['Sign in with an incorrect password.','A useful error appears and access is denied.'],
['Close and reopen the app after successful login.','A valid saved session restores the correct user and role.'],
['Log out, then reopen the app.','The login screen appears and the previous session cannot reopen protected workflows.']]);
add('worker','BREG','Bottle Registration',[
['Select a bottle type and scan a new QR matching its configured prefix and four-digit number; register the batch.','The bottle is registered once under the selected type and appears in the upload result.'],
['Register a company-owned bottle, then a customer-owned bottle.','Each bottle retains its selected ownership.'],
['Register Brand New and Second Hand bottles with valid details.','The selected condition and entered details are saved correctly.'],
['Scan a QR that does not match the selected type format.','The scan is rejected with a useful format message.'],
['Scan the same bottle twice in one registration batch.','The batch contains only one entry for that bottle.'],
['Attempt to register a bottle already registered in the system.','The duplicate is identified and no duplicate registration is created.'],
['Cancel the registration confirmation.','No registration is submitted; the batch remains available for review.'],
['Clear a scanned batch and confirm Clear.','The pending batch is cleared without registering bottles.']]);
add('worker','RFIL','Refill',[
['Scan an eligible healthy registered bottle and save the refill batch.','One refill record is created and the bottle becomes ready for loading.'],
['Scan several eligible bottles, including a repeated QR.','All unique bottles appear once; the batch count matches the unique scans.'],
['Scan an unregistered QR, continue, assign its bottle type and save.','The QR is registered with the selected type and its refill is recorded.'],
['Scan several unregistered QRs; assign types in groups and revise one before saving.','Every QR uses its final selected type.'],
['Cancel type selection or choose Continue Scanning before save.','No refill batch is submitted; scanning can continue.'],
['Scan a damaged or missing bottle; attempt a condition update without a note.','The required note is requested and the incomplete update is not saved.'],
['Skip the condition update for a bottle requiring recovery.','The bottle is not added to the refill batch and its condition is unchanged.'],
['Restore a bottle to healthy with the required note and complete refill.','The condition update is recorded and the eligible bottle can be refilled.'],
['Scan a bottle requiring a lifecycle jump; provide the requested reason and save.','The reason remains attached to the correct bottle and the confirmed transition is saved.'],
['Disconnect the development API during refill lookup, then restore it and retry.','A useful error appears; retry succeeds without creating duplicate refill records.']]);
add('worker','RHIS','Refill Records',[
['Open Ready for Loading after saving a refill.','The newly refilled eligible bottle is listed with the correct details.'],
['Open Refill History and inspect a recent batch.','Bottle details and refill date/time agree with the saved batch.'],
['Open refill records using a development account with no matching records.','A clear empty state appears without an endless loading indicator.']]);
add('worker','SDSP','Dispensers',[
['Register a new dispenser with valid details.','Registration succeeds and the dispenser appears in inventory.'],
['Attempt to register an existing dispenser number.','The duplicate is reported and entered details remain available for correction.'],
['Scan a picked-up dispenser using Return Scan.','The dispenser return is recorded and inventory reflects its station state.'],
['Record maintenance with the required details and resulting state.','Maintenance details are saved and the dispenser reflects the selected resulting state.'],
['Open dispenser actions as a station-worker-only account.','Station return and maintenance actions are available; rider load, delivery and pickup actions are absent.']]);
add('rider','LOAD','Vehicle Loading',[
['Scan a ready-for-loading bottle and confirm vehicle loading.','The bottle is added once to the rider vehicle and loading counts update.'],
['Enter an eligible bottle number manually and confirm loading.','The same bottle details and validation apply as with a camera scan.'],
['Scan the same bottle repeatedly within a loading batch.','The bottle appears once and counts are not inflated.'],
['Remove one scanned bottle before confirming.','The removed bottle is excluded from the saved batch.'],
['Start a new load with undelivered bottles from a previous batch; review and confirm carry-over.','Carry-over bottles and counts are shown and retained in the new trip as confirmed.'],
['Open load trip history and inspect a trip.','Trip counts, dates and bottle details match the saved loading activity.'],
['Fail loading confirmation by disconnecting the API; reconnect, refresh counts and retry.','An error appears and scanned bottles remain available for retry.'],
['Leave a loading screen with unsaved scans; choose Stay, then Discard.','Stay retains scans; Discard exits without saving those pending scans.']]);
add('rider','DLVR','Delivery',[
['Open Assigned Orders for the signed-in rider.','The rider sees the applicable bottle delivery assignments; dispenser assignments are excluded from this list.'],
['Open an assigned order and review customer, items, quantities and totals.','The displayed information agrees with the development order.'],
['Open a promotional order with known included and excess quantities.','The displayed billed total uses the configured promotion and excess pricing.'],
['Scan the required eligible bottles and confirm full delivery.','The delivery is recorded with the correct bottles and completed quantity.'],
['Attempt delivery confirmation with no scanned bottles.','Confirmation is blocked with a request to scan at least one bottle.'],
['Attempt to confirm more bottles than the ordered quantity.','Confirmation is blocked with a bottle-count error.'],
['Scan fewer bottles than ordered; attempt confirmation without a reason.','The partial-delivery reason is required before confirmation.'],
['Confirm a partial delivery with a reason.','Only the confirmed quantity is recorded and the reason is retained.'],
['Scan the same bottle twice for an order.','The bottle is counted once and duplicate delivery is prevented.'],
['Cancel a required lifecycle-jump dialog before saving delivery.','The unconfirmed transition is not saved.'],
['Disconnect the API during delivery submission.','The specific failure is shown and the screen does not report a successful delivery.']]);
add('rider','PICK','Pickup',[
['Open Pickup Orders and inspect an assigned pickup.','The customer and pickup details match the assigned order.'],
['Scan eligible bottles and confirm a customer pickup.','The actual scanned bottles are recorded as picked up by the rider.'],
['Scan a bottle before selecting a pickup order where the scan-first flow is available.','The flow resolves the relevant pickup/customer details and allows review before saving.'],
['Scan an unregistered pickup QR and complete the prompted details.','The accepted QR is tracked with its selected details and counted once.'],
['Scan a bottle already included in the pickup.','A useful duplicate message appears and the pickup count does not increase.'],
['Scan a damaged or missing bottle and respond to its condition prompt.','The condition decision and required note are applied to the correct bottle before acceptance.'],
['Disconnect the API during pickup submission.','An error appears and pickup is not reported as successfully completed.']]);
add('rider','RETN','Vehicle Returns',[
['Scan an eligible picked-up bottle and confirm its station return.','The return is recorded and vehicle/station counts update correctly.'],
['Scan a bottle that the API rejects for return.','The rejection reason appears and the bottle is excluded from the return list.'],
['Perform a return requiring a lifecycle-jump reason.','The reason is required and is saved against the correct returned bottle.'],
['Fail return confirmation, restore connectivity and retry after refreshing counts.','The scanned list is retained and the successful retry records each return once.']]);
add('rider','PAYM','Payments',[
['Open payment for an order with an existing partial payment.','The remaining balance reflects the current amount already paid.'],
['Record a valid cash payment equal to the remaining balance.','The payment is recorded once and the balance becomes zero.'],
['Record a valid cash payment below the remaining balance.','The payment is recorded and the balance decreases by the entered amount.'],
['Submit a blank, zero, negative or nonnumeric payment amount.','The invalid amount is rejected without creating a payment.'],
['Enter a payment greater than the remaining balance.','The overpayment is rejected with a useful message.'],
['Choose GCash and attempt submission without a receipt photo.','A receipt photo is required and submission is blocked.'],
['Submit valid GCash and Bank payments with a receipt photo.','Each payment retains its selected method, amount and receipt photo.'],
['Open a fully settled order.','The remaining balance is zero and additional payment submission is disabled.'],
['Choose Skip Payment; test Cancel and Continue separately.','Cancel stays on payment; Continue proceeds without creating a payment.'],
['Fail remaining-balance retrieval, then restore connectivity and select Retry.','Payment cannot proceed with an unknown balance; Retry retrieves the current balance.']]);
add('rider','RCPT','Receipt and Acknowledgement',[
['Complete a delivery requiring acknowledgement; enter receiver name and draw a signature.','The acknowledgement step accepts the receiver name and a valid signature.'],
['Attempt acknowledgement with a missing receiver name or missing signature.','The required name/signature message appears and completion is blocked.'],
['Change signature orientation while entering an acknowledgement.','The receiver name and existing signature strokes are preserved.'],
['Open the receipt after completing a delivery or pickup.','The receipt shows the correct order, rider, customer and actual bottle quantity.'],
['Fail receipt retrieval, then restore connectivity and retry.','A useful error and retry action appear; the correct receipt loads after retry.']]);
add('rider','HIST','Transaction History',[
['Open transaction history and view a transaction detail sheet.','Customer, transaction and payment details agree with the saved transaction.'],
['Open history with no records.','A clear empty state appears.'],
['Fail history retrieval, then reconnect and retry.','Loading stops with an error; retry loads history successfully.']]);
add('rider','RDSP','Dispensers',[
['Load an available dispenser using Load Scan.','The dispenser lifecycle changes from AVAILABLE to LOADED.'],
['Deliver the loaded dispenser to the selected customer.','The delivery is recorded for that customer and lifecycle changes to DELIVERED.'],
['Pick up a delivered dispenser, then return it at the station.','The pickup and return are recorded in sequence and inventory reflects the latest state.'],
['Perform an out-of-sequence dispenser scan without the required reason.','The transition cannot be saved until the required reason is supplied.']]);
add('rider','ROLE','Role Access',[
['Sign in as a rider-only account and inspect the dashboard.','Rider workflows are available and the Refill action is absent.'],
['Sign in as an account with both rider and station worker roles; open Refill.','The Refill action is available and opens the refill workflow.']]);
for(const role of ['worker','rider']) add(role,role==='worker'?'SWUI':'RDUI','Mobile Usability',[
['Open the role workflows on a small phone with large system text; scroll and use primary actions.','Labels, dialogs, scanned lists and primary actions remain readable and reachable without overflow.'],
['Deny camera permission and attempt scanning; then allow permission and retry.','The app provides useful feedback without crashing and scanning can resume after permission is granted.']]);
const headers=['Test Case Number','Module','Test Scenario','Expected Output','Actual Output','Comments','Status'];
for(const [key,name] of [['worker','Station Worker (Refiller)'],['rider','Rider']]){
 const sh=wb.worksheets.add(name), rows=groups[key], last=rows.length+7;
 sh.showGridLines=false;sh.tabColor=key==='worker'?'#0369A1':'#4338CA';
 sh.getRange(`A1:G${last}`).format.font={name:'Arial',size:11,color:'#172033'};
 sh.getRange('A2').values=[[`Syawla UAT | ${name}`]];sh.getRange('A2').format.font={name:'Arial',size:16,bold:true};
 sh.getRange('A3').values=[['Tester: __________________    Test date: __________________    App build: __________________']];
 sh.getRange('A4').values=[['Device / OS: __________________    Development API / dataset: __________________']];
 sh.getRange('A5').values=[['Record observed results in Actual Output; add evidence / defect references in Comments. Cases have not been executed.']];
 sh.getRange('A6').values=[['Statuses: Not Run | Pass | Fail | Blocked | Not Applicable. Use Comments to explain Blocked or Not Applicable.']];
 sh.getRange('A7:G7').values=[headers];sh.getRange(`A8:G${last}`).values=rows;
 sh.getRange(`A7:G${last}`).format.wrapText=true;sh.getRange(`A7:G${last}`).format.verticalAlignment='top';
 const widths=[155,165,440,440,280,240,135]; widths.forEach((w,i)=>sh.getRange(`${String.fromCharCode(65+i)}7:${String.fromCharCode(65+i)}${last}`).format.columnWidthPx=w);
 sh.getRange('A2:G6').format.rowHeight=23;
 sh.getRange('A7:G7').format={fill:'#172554',font:{name:'Arial',size:11,bold:true,color:'#FFFFFF'},horizontalAlignment:'center',verticalAlignment:'center',rowHeight:32,wrapText:true};
 sh.getRange(`A8:G${last}`).format.rowHeight=72;
 sh.getRange(`E8:G${last}`).format.fill='#FFF8E6';
 sh.getRange(`G8:G${last}`).dataValidation={rule:{type:'list',values:['Not Run','Pass','Fail','Blocked','Not Applicable']}};
 for(const [status,color] of [['Pass','#DCFCE7'],['Fail','#FEE2E2'],['Blocked','#FFEDD5'],['Not Applicable','#E2E8F0']])sh.getRange(`G8:G${last}`).conditionalFormats.add('containsText',{text:status,format:{fill:color}});
 let prev='';rows.forEach((r,i)=>{if(r[1]!==prev){sh.getRange(`A${i+8}:D${i+8}`).format.borders={top:{style:'medium',color:'#94A3B8'}};prev=r[1];}});
 sh.tables.add(`A7:G${last}`,true,key==='worker'?'WorkerUAT':'RiderUAT');sh.freezePanes.freezeRows(7);
}
wb.recalculate();
for(const name of ['Station Worker (Refiller)','Rider']){
 console.log((await wb.inspect({kind:'table',range:`'${name}'!A7:G9`,tableMaxRows:3,tableMaxCols:7,maxChars:2000})).ndjson);
 const blob=await wb.render({sheetName:name,range:'A7:G11',scale:1,format:'png'});
 await fs.writeFile(new URL(name==='Rider'?'rider_preview.png':'worker_preview.png',import.meta.url),new Uint8Array(await blob.arrayBuffer()));
}
const output=await SpreadsheetFile.exportXlsx(wb);await output.save(new URL('Syawla_Mobile_UAT.xlsx',import.meta.url).pathname.replace(/^\/(\w:)/,'$1'));
console.log(JSON.stringify({worker:groups.worker.length,rider:groups.rider.length,total:groups.worker.length+groups.rider.length}));
