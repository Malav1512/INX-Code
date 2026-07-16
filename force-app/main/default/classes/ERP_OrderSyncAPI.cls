/**
 * @description       : ERP Order Sync API — Handles Order, Order Product, Asset, and Asset Line Item sync.
 *                      Merged from ERP_OrderSyncAPI (Order/OrderProduct) and AssetERP_OrderSyncAPI (Asset/ALI).
 * @author            :
 * @last modified on  : 05-19-2026
**/
@RestResource(urlMapping='/erp/order/*')
global with sharing class ERP_OrderSyncAPI {

    // =============================================
    // MAIN POST METHOD
    // =============================================

    @HttpPost
    global static ERPResponse doPost() {

        List<ResultWrapper>      results      = new List<ResultWrapper>();
        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c>       auditLogs    = new List<Audit_Log__c>();

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;

        Savepoint  sp   = Database.setSavepoint();
        RootPayload root;

        try {
            // ── ERR-ORD-001: Parse payload ──────────────────────────────────
            try {
                root = (RootPayload) JSON.deserialize(
                    req.requestBody.toString(), RootPayload.class
                );
            } catch (Exception parseEx) {
                String parseErrMsg = 'Invalid request body — JSON parsing failed: ' + parseEx.getMessage();
                createPayload(req.requestBody != null ? req.requestBody.toString() : '', 'ERROR', 'salesorder', parseErrMsg);
                res.statusCode = 400;
                return error(res, 400, 'ERR-ORD-001', parseErrMsg);
            }

            // ── ERR-ORD-002: Validate salesOrder / orderId ──────────────────
            if (root == null || root.salesOrder == null || String.isBlank(root.salesOrder.orderId)) {
                createPayload(req.requestBody != null ? req.requestBody.toString() : '', 'ERROR', 'salesorder', 'No salesOrder or orderId found in payload.');
                res.statusCode = 400;
                return error(res, 400, 'ERR-ORD-002', 'No salesOrder or orderId found in payload.');
            }

            String erpOrderId   = root.salesOrder.orderId;
            String cid          = root.salesOrder.customerId;
            String currencyCode = (root.salesOrder.monetoryCurrencyId == 'CDN')
                                  ? 'CAD' : root.salesOrder.monetoryCurrencyId;

            // ── ERR-ORD-003: Resolve Account ────────────────────────────────
            Id accountId = null;
            if (String.isNotBlank(cid)) {
                List<Account> accList = [SELECT Id FROM Account WHERE Customer_Number__c = :cid LIMIT 1];
                if (!accList.isEmpty()) {
                    accountId = accList[0].Id;
                }
            }

            if (accountId == null) {
                String errMsg = String.isBlank(cid)
                    ? '[orderId: ' + erpOrderId + '] — customerId (CID) is missing in payload'
                    : '[orderId: ' + erpOrderId + '] — Account not found for CID: ' + cid;

                ResultWrapper rw = new ResultWrapper(erpOrderId, 'FAILED', null, errMsg);
                rw.errorCode = 'ERR-ORD-003';
                results.add(rw);
                logsToInsert.add(createLog('Order', erpOrderId, 'FAILED', errMsg));
                createPayload(req.requestBody != null ? req.requestBody.toString() : '', 'ERROR', 'salesorder', errMsg);
                safeInsertLogs(logsToInsert);
                res.statusCode = 404;
                return new ERPResponse(false, results);
            }

            Boolean isUpdate = false;
            Id sfOrderId = null;
            List<Order__c> existingOrders = [SELECT Id FROM Order__c WHERE ERP_Order_ID__c = :erpOrderId LIMIT 1];
            if (!existingOrders.isEmpty()) {
                isUpdate = true;
                sfOrderId = existingOrders[0].Id;
            }

            Map<String, Asset_Line_Item__c> oldALIMap = new Map<String, Asset_Line_Item__c>();
            if (sfOrderId != null) {
                for (Asset_Line_Item__c ali : [
                    SELECT SerialNumber__c, Part_ID__c, End_User_Account__c, Reason__c, Recalled__c
                    FROM Asset_Line_Item__c
                    WHERE Order__c = :sfOrderId
                      AND SerialNumber__c != null
                      AND Part_ID__c != null
                ]) {
                    String partIdStr = ali.Part_ID__c != null ? ali.Part_ID__c : '';
                    String serialStr = ali.SerialNumber__c != null ? ali.SerialNumber__c : '';
                    String key = (erpOrderId.trim() + '|' + partIdStr.trim() + '|' + serialStr.trim()).toUpperCase();
                    oldALIMap.put(key, ali);
                }
            }

            String likePattern = erpOrderId + '_%';
            Map<String, Order_Product__c> existingLineMap = new Map<String, Order_Product__c>();
            for (Order_Product__c li : [
                SELECT Id, ERP_OLI_ID__c
                FROM   Order_Product__c
                WHERE  ERP_OLI_ID__c LIKE :likePattern
            ]) {
                existingLineMap.put(li.ERP_OLI_ID__c, li);
            }

            try {
                Order__c ord = buildOrder(root.salesOrder, root.address, accountId);

                Savepoint orderSp = Database.setSavepoint();
                try {
                    if (sfOrderId != null) {
                        // 1. Delete ALIs belonging to this order
                        List<Asset_Line_Item__c> existingALIs = [SELECT Id FROM Asset_Line_Item__c WHERE Order__c = :sfOrderId];
                        if (!existingALIs.isEmpty()) {
                            delete existingALIs;
                        }
                        // 2. Delete Assets belonging to this order
                        List<Asset> existingAssets = [SELECT Id FROM Asset WHERE Order__c = :sfOrderId];
                        if (!existingAssets.isEmpty()) {
                            delete existingAssets;
                        }
                        // 3. Delete Order Products belonging to this order
                        List<Order_Product__c> existingOPs = [SELECT Id FROM Order_Product__c WHERE Order__c = :sfOrderId];
                        if (!existingOPs.isEmpty()) {
                            delete existingOPs;
                        }
                        existingLineMap.clear();
                    }

                    upsert ord Order__c.ERP_Order_ID__c;
                    sfOrderId = ord.Id;
                    createPayload(req.requestBody.toString(), 'SUCCESS', 'salesorder', null);
                } catch (DmlException dmlEx) {
                    String dmlMsg = 'Order upsert failed — DML exception: ' + dmlEx.getMessage();
                    ResultWrapper rw = new ResultWrapper(erpOrderId, 'FAILED', null, dmlMsg);
                    rw.errorCode = 'ERR-ORD-004';
                    results.add(rw);
                    logsToInsert.add(createLog('Order', erpOrderId, 'FAILED', dmlMsg));
                    safeInsertLogs(logsToInsert);
                    createPayload(req.requestBody.toString(), 'ERROR', 'salesorder', dmlMsg);
                    res.statusCode = 409;
                    return new ERPResponse(false, results);
                }

                sfOrderId = ord.Id;
                Boolean hasLineError = false;
                List<LineItemResult> lineResults = new List<LineItemResult>();

                try {
                    lineResults = processLineItemsBulk(
                        root.lineItems, sfOrderId, erpOrderId, existingLineMap, logsToInsert
                    );
                    for (LineItemResult lr : lineResults) {
                        if (lr.status == 'FAILED') {
                            hasLineError = true;
                            break;
                        }
                    }
                } catch (Exception lineEx) {
                    hasLineError = true;
                    String lineErrMsg = 'Line item bulk upsert failed — '
                        + lineEx.getTypeName() + ': ' + lineEx.getMessage();
                    LineItemResult lr = new LineItemResult('ALL', 'FAILED', lineErrMsg);
                    lr.errorCode = 'ERR-OP-002';
                    lineResults.add(lr);
                    logsToInsert.add(createLog('Order Product', erpOrderId, 'FAILED', lineErrMsg));
                }

                if (hasLineError) {
                    Database.rollback(orderSp);

                    for (LineItemResult lr : lineResults) {
                        if (lr.status != 'FAILED') {
                            lr.status    = 'FAILED';
                            lr.errorCode = 'ERR-OP-002';
                            lr.error     = 'Order rolled back due to failure in one or more line items';
                        }
                    }

                    ResultWrapper rw = new ResultWrapper(
                        erpOrderId, 'FAILED', null,
                        'One or more line items failed — Order was not saved'
                    );
                    rw.errorCode  = 'ERR-OP-002';
                    rw.lineItems  = lineResults;
                    results.add(rw);
                    logsToInsert.add(createLog(
                        'Order', erpOrderId, 'FAILED',
                        'Order rolled back — line item validation/processing failed'
                    ));
                    createPayload(req.requestBody.toString(), 'ERROR', 'Order Line Items', 'One or more line items failed — Order was not saved');
                    safeInsertLogs(logsToInsert);
                    res.statusCode = 400;
                   return new ERPResponse(false, results);
                }

                // Boolean hasAssetError = processAssets(
                //     root.lineItems, sfOrderId, erpOrderId, accountId,
                //     cid, root.salesOrder.EndUser, lineResults, logsToInsert, currencyCode
                // );

                Boolean hasAnyLineFailure = false;

                for (LineItemResult lr : lineResults) {
                    if (lr.status == 'FAILED') {
                        hasAnyLineFailure = true;
                        break;
                    }
                }

                Boolean hasAssetError = false;

                if (!hasAnyLineFailure) {
                    hasAssetError = processAssets(
                        root.lineItems,
                        sfOrderId,
                        erpOrderId,
                        accountId,
                        cid,
                        root.salesOrder.EndUser,
                        lineResults,
                        logsToInsert,
                        currencyCode,
                        oldALIMap
                    );
                }

                // ── ERR-AST-001: Asset or ALI failed — roll back entire order ──
                if (hasAssetError) {
                    Database.rollback(orderSp);

                    for (LineItemResult lr : lineResults) {

                        lr.status    = 'FAILED';
                        lr.errorCode = 'ERR-AST-001';
                        lr.error     = 'Order rolled back due to failure in one or more Assets or Asset Line Items';

                        if (lr.assets != null && !lr.assets.isEmpty()) {

                            for (AssetResult ar : lr.assets) {

                                if (ar.status != 'FAILED') {

                                    ar.status = 'FAILED';

                                    if (String.isBlank(ar.errorMessage)) {
                                        ar.errorMessage =
                                            'Transaction rolled back due to failure in another Asset or Asset Line Item';
                                    }

                                    if (String.isBlank(ar.errorCode)) {
                                        ar.errorCode = 'ERR-AST-001';
                                    }
                                }
                            }
                        }
                    }

                    ResultWrapper rw = new ResultWrapper(
                        erpOrderId, 'FAILED', null,
                        'One or more Assets or Asset Line Items failed — Order was not saved'
                    );
                    rw.errorCode  = 'ERR-AST-001';
                    rw.lineItems  = lineResults;
                    results.add(rw);

                    logsToInsert.add(createLog(
                        'Order',
                        erpOrderId,
                        'FAILED',
                        'Order rolled back — Asset/Asset Line Item validation or processing failed'
                    ));

                    createPayload(
                        req.requestBody.toString(),
                        'ERROR',
                        'Asset',
                        'One or more Assets or Asset Line Items failed — Order was not saved'
                    );

                    safeInsertLogs(logsToInsert);

                    res.statusCode = 400;

                    return new ERPResponse(false, results);
                }

                logsToInsert.add(createLog(
                    'Order', erpOrderId,
                    isUpdate ? 'UPDATED' : 'CREATED',
                    'SUCCESS'
                ));
                //createPayload(req.requestBody.toString(), 'SUCCESS', 'salesorder', null);

                ResultWrapper wrap = new ResultWrapper(
                    erpOrderId,
                    isUpdate ? 'UPDATED' : 'CREATED',
                    sfOrderId,
                    null
                );
                wrap.lineItems = lineResults;
                results.add(wrap);

            } catch (Exception ex) {
                String exMsg = 'Unexpected error during Order sync — '
                    + ex.getTypeName() + ': ' + ex.getMessage();
                ResultWrapper rw = new ResultWrapper(erpOrderId, 'FAILED', null, exMsg);
                rw.errorCode = 'ERR-ORD-005';
                results.add(rw);
                logsToInsert.add(createLog('Order', erpOrderId, 'FAILED', exMsg));
                createPayload(req.requestBody != null ? req.requestBody.toString() : '', 'ERROR', 'salesorder', exMsg);
            }

            safeInsertLogs(logsToInsert);

            if (!auditLogs.isEmpty()) {
                try {
                    insert auditLogs;
                } catch (Exception logEx) {
                    System.debug('ERR-LOG-001 — Audit_Log__c write failed: ' + logEx.getMessage());
                }
            }

            return new ERPResponse(true, results);

        } catch (Exception e) {
            Database.rollback(sp);
            String exMsg = 'Unexpected error during Order sync — '
                + e.getTypeName() + ': ' + e.getMessage();
            createPayload(req.requestBody != null ? req.requestBody.toString() : 'NULL', 'ERROR', 'salesorder', exMsg);
            res.statusCode = 500;
            return error(res, 500, 'ERR-ORD-005', exMsg);
        }
    }

    // =============================================
    // BULK LINE ITEM PROCESSING
    // =============================================
    private static List<LineItemResult> processLineItemsBulk(
        List<LineItemWrapper>         lines,
        Id                            orderId,
        String                        erpOrderId,
        Map<String, Order_Product__c> existingMap,
        List<Integration_Log__c>      logs
    ) {
        List<Order_Product__c> toInsert         = new List<Order_Product__c>();
        List<Order_Product__c> toDelete         = new List<Order_Product__c>();
        List<LineItemResult>   results           = new List<LineItemResult>();
        List<Integer>          toInsertResultIdx = new List<Integer>();

        if (lines == null || lines.isEmpty()) return results;

        // Collect all cleaned product names in one pass for bulk lookup
        Set<String> allCleanedNames = new Set<String>();
        for (LineItemWrapper ln : lines) {
            if (ln.isDeleted == true) continue;
            Map<String, String> parsedRef   = cleanMiscReferenceForProduct(ln.miscReference);
            String              cleanedName = parsedRef.get('cleanedName');
            if (String.isNotBlank(cleanedName)) {
                allCleanedNames.add(cleanedName);
            }
        }

        Map<String, Id> productNameToId = new Map<String, Id>();
        if (!allCleanedNames.isEmpty()) {
            for (Product2 p : [SELECT Id, Name FROM Product2 WHERE Name IN :allCleanedNames]) {
                productNameToId.put(p.Name, p.Id);
            }
        }

        for (LineItemWrapper ln : lines) {

            if (String.isBlank(String.valueOf(ln.lineNo))) {

                String errMsg = '[erpOrderId: ' + erpOrderId +
                    '] — lineNo is required';

                LineItemResult lr = new LineItemResult(
                    null,
                    'FAILED',
                    errMsg
                );

                lr.errorCode = 'ERR-OP-VAL-001';

                results.add(lr);

                logs.add(createLog(
                    'Order Product',
                    erpOrderId,
                    'FAILED',
                    errMsg
                ));

                continue;
            }

            String extId = erpOrderId + '_' + ln.lineNo;

            try {
                if (ln.isDeleted == true) {
                    results.add(new LineItemResult(String.valueOf(ln.lineNo), 'DELETED', null));
                    logs.add(createLog('Order Product', extId, 'DELETED', 'SUCCESS'));
                    continue;
                }

                Map<String, String> parsedRef          = cleanMiscReferenceForProduct(ln.miscReference);
                String              cleanedProductName = parsedRef.get('cleanedName');
                String              removedSuffix       = parsedRef.get('suffix');

                String lineDescription;
                if (String.isNotBlank(ln.miscReference)) {
                    lineDescription = ln.miscReference;
                } else if (String.isNotBlank(ln.partId)) {
                    lineDescription = ln.partId;
                } else {
                    lineDescription = 'NO DESCRIPTION';
                }

                Boolean isUpdate  = existingMap.containsKey(extId);
                Id      productId = productNameToId.get(cleanedProductName);

                toInsert.add(new Order_Product__c(
                    ERP_OLI_ID__c                    = extId,
                    Order__c                         = orderId,
                    Order_Line_No__c                 = ln.lineNo,
                    Quantity__c                      = parseInteger(ln.quantity),
                    Product_Code__c                  = String.isNotBlank(ln.partId) ? ln.partId : '',
                    Product__c                       = productId,
                    Custom_Part_ID__c                = removedSuffix,
                    Line_Description__c              = lineDescription,
                    Line_Spec__c                     = ln.lineSpec,
                    Unit_of_Measure__c               = ln.uom,
                    Unit_Price__c                    = parseDecimal(ln.unitPrice),
                    SalesPrice__c                    = parseDecimal(ln.netUnitPrice),
                    Discount__c                      = parseDecimal(ln.discountPercent),
                    Line_Total__c                    = parseDecimal(ln.extension),
                    TotalPrice_after_Discount__c     = parseDecimal(ln.extensionWithDisc),
                    TotalPrice_After_Discount_USD__c = parseDecimal(ln.extensionWithDiscUSD),
                    Revenue_Account_ID__c            = ln.revenueAcctId,
                    Revenue_Account_Description__c   = ln.revenueAcctDescr,
                    Shipped_Quantity__c              = parseInteger(ln.shippedQty),
                    Device_Part_ID__c                = ln.partId,
                    ServiceCharge_ID__c              = ln.serviceChargeId,
                    TotalPrice_USD__c                = parseDecimal(ln.extensionUSD)
                ));

                LineItemResult lr = new LineItemResult(
                    String.valueOf(ln.lineNo),
                    isUpdate ? 'UPDATED' : 'CREATED',
                    null
                );
                results.add(lr);
                toInsertResultIdx.add(results.size() - 1);
                logs.add(createLog('Order Product', extId, isUpdate ? 'UPDATED' : 'CREATED', 'SUCCESS'));

            } catch (Exception e) {
                // ── ERR-OP-002: General line item processing exception ────────
                String errMsg = '[erpOrderId: ' + erpOrderId + ', extId: ' + extId
                    + '] — ' + e.getMessage();
                LineItemResult lr = new LineItemResult(String.valueOf(ln.lineNo), 'FAILED', errMsg);
                lr.errorCode = 'ERR-OP-002';
                results.add(lr);
                logs.add(createLog('Order Product', extId, 'FAILED', errMsg));
            }
        }

        if (!toInsert.isEmpty()) {
            try {
                List<Database.SaveResult> opResults =
                    Database.insert(toInsert, false);

                for (Integer i = 0; i < opResults.size(); i++) {
                    Database.SaveResult ur     = opResults[i];
                    Integer             resIdx = toInsertResultIdx[i];
                    Order_Product__c    op     = toInsert[i];

                    if (!ur.isSuccess()) {
                        List<String> errs = new List<String>();
                        for (Database.Error e : ur.getErrors()) errs.add(e.getMessage());
                        String errStr = String.join(errs, '; ');

                        LineItemResult lr = results[resIdx];
                        lr.status    = 'FAILED';
                        lr.errorCode = 'ERR-OP-002';
                        lr.error     = errStr;
                        logs.add(createLog('Order Product', op.ERP_OLI_ID__c, 'FAILED', errStr));
                        //createPayload(op.ERP_OLI_ID__c, 'ERROR', 'OrderProduct', errStr);
                    } else {
                        //createPayload(op.ERP_OLI_ID__c, 'SUCCESS', 'OrderProduct', null);
                    }
                }
            } catch (Exception insertEx) {
                String errMsg = 'Order Product bulk insert exception: ' + insertEx.getMessage();
                for (Integer resIdx : toInsertResultIdx) {
                    LineItemResult lr = results[resIdx];
                    if (lr.status != 'FAILED') {
                        lr.status    = 'FAILED';
                        lr.errorCode = 'ERR-OP-002';
                        lr.error     = errMsg;
                    }
                }
                logs.add(createLog('Order Product', erpOrderId, 'FAILED', errMsg));
                //createPayload(erpOrderId, 'ERROR', 'OrderProduct', errMsg);
            }
        }

        if (!toDelete.isEmpty()) {
            try {
                delete toDelete;
            } catch (DmlException delEx) {
                logs.add(createLog('Order Product', erpOrderId, 'FAILED',
                    'Delete failed: ' + delEx.getMessage()));
                //createPayload(erpOrderId, 'ERROR', 'OrderProduct', 'Delete failed: ' + delEx.getMessage());
            }
        }

        return results;
    }

    // =============================================
    // ASSET PROCESSING — Routes each line item to the correct scenario
    // Returns TRUE if any Asset or Asset Line Item failed (triggers full rollback in caller)
    // =============================================
    private static Boolean processAssets(
        List<LineItemWrapper>    lines,
        Id                       orderId,
        String                   erpOrderId,
        Id                       accountId,
        String                   customerId,
        String                   endUser,
        List<LineItemResult>     lineResults,
        List<Integration_Log__c> logs,
        String                   currencyCode,
        Map<String, Asset_Line_Item__c> oldALIMap
    ) {
        if (lines == null || lines.isEmpty() || accountId == null) return false;

        List<Integer> serializedAssetLines    = new List<Integer>();
        List<Integer> nonSerializedPartLines  = new List<Integer>();
        List<Integer> genericAssetLines       = new List<Integer>();

        for (Integer i = 0; i < lines.size(); i++) {
            LineItemWrapper ln = lines[i];
            if (ln.isDeleted == true) continue;

            // REQUIRED VALIDATION
            if (String.isBlank(String.valueOf(ln.lineNo))) {

                String errMsg =
                    '[erpOrderId: ' + erpOrderId +
                    '] — lineNo is required for Asset processing';

                logs.add(createLog(
                    'Asset',
                    erpOrderId,
                    'FAILED',
                    errMsg
                ));

                lineResults[i].status = 'FAILED';
                lineResults[i].errorCode = 'ERR-AST-VAL-002';
                lineResults[i].error = errMsg;

                return true;
            }

            Boolean hasPartId = String.isNotBlank(ln.partId);
            Boolean hasAssets = (ln.assets != null && !ln.assets.isEmpty());

            if (hasPartId && hasAssets) {
                serializedAssetLines.add(i);
            } else if (hasPartId && !hasAssets) {
                nonSerializedPartLines.add(i);
            } else {
                genericAssetLines.add(i);
            }
        }

        Boolean hasError = false;

        hasError = processSerializedAssets(
            lines, serializedAssetLines, orderId, erpOrderId,
            accountId, customerId, endUser, lineResults, logs, currencyCode, oldALIMap
        ) || hasError;

        hasError = processNonSerializedAssetsWithPart(
            lines, nonSerializedPartLines, orderId, erpOrderId,
            accountId, customerId, endUser, lineResults, logs, currencyCode
        ) || hasError;

        hasError = processGenericAssetsWithoutPart(
            lines, genericAssetLines, orderId, erpOrderId,
            accountId, customerId, endUser, lineResults, logs, currencyCode
        ) || hasError;

        return hasError;
    }

    // =============================================
    // SCENARIO 4.1 + 4.2 — Serialized products
    // =============================================
    private static Boolean processSerializedAssets(
        List<LineItemWrapper>    lines,
        List<Integer>            lineIndexes,
        Id                       orderId,
        String                   erpOrderId,
        Id                       accountId,
        String                   customerId,
        String                   endUser,
        List<LineItemResult>     lineResults,
        List<Integration_Log__c> logs,
        String                   currencyCode,
        Map<String, Asset_Line_Item__c> oldALIMap
    ) {
        if (lineIndexes.isEmpty()) return false;
        Boolean hasAssetOrALIError = false;

        // STEP A: Collect all serials
        Map<String, Integer>      serialToLineIndex = new Map<String, Integer>();
        Map<String, AssetWrapper> serialToWrapper   = new Map<String, AssetWrapper>();
        Set<Id>                   allImpactedAssetIds = new Set<Id>();

        for (Integer idx : lineIndexes) {
            LineItemWrapper ln = lines[idx];
            if (ln.assets == null) continue;

            for (AssetWrapper aw : ln.assets) {
                if (String.isBlank(aw.deviceSerialNumber)) {
                    String errMsg = 'Serial Number is missing for this asset';
                    logs.add(createLog('Asset_Line_Item__c', 'BLANK_SERIAL', 'FAILED', errMsg));

                    AssetResult ar   = new AssetResult();
                    ar.serialNumber  = null;
                    ar.status        = 'FAILED';
                    ar.errorCode     = 'ERR-ALI-VAL-002';
                    ar.errorMessage  = errMsg;
                    lineResults[idx].assets.add(ar);
                    lineResults[idx].status = 'FAILED';
                    hasAssetOrALIError = true;
                    continue;
                }
                String cleanSerial = aw.deviceSerialNumber.trim();
                if (serialToWrapper.containsKey(cleanSerial)) {

                    String dupErrMsg ='Duplicate serial found in payload: ' + cleanSerial;

                    logs.add(createLog('Asset_Line_Item__c',cleanSerial,'FAILED',dupErrMsg));

                    AssetResult ar = new AssetResult();
                    ar.serialNumber = cleanSerial;
                    ar.status = 'FAILED';
                    ar.errorCode = 'ERR-ALI-VAL-003';
                    ar.errorMessage = dupErrMsg;

                    lineResults[idx].assets.add(ar);
                    lineResults[idx].status = 'FAILED';
                    
                    return true;
                }

                serialToWrapper.put(cleanSerial, aw);
                serialToLineIndex.put(cleanSerial, idx);
            }
        }

        if (serialToWrapper.isEmpty()) return false;

        // STEP B: Always recreate brand-new Assets and ALIs

        // STEP D: Group serials by composite key
        Map<String, List<String>> assetKeyToSerials = new Map<String, List<String>>();
        Map<String, Integer>      assetKeyToLineIdx = new Map<String, Integer>();

        for (String serial : serialToWrapper.keySet()) {
            Integer         lineIdx      = serialToLineIndex.get(serial);
            LineItemWrapper ln           = lines[lineIdx];
            String          compositeKey = erpOrderId + '_' + ln.lineNo;

            if (!assetKeyToSerials.containsKey(compositeKey)) {
                assetKeyToSerials.put(compositeKey, new List<String>());
                assetKeyToLineIdx.put(compositeKey, lineIdx);
            }
            assetKeyToSerials.get(compositeKey).add(serial);
        }

        // STEP E: Build and validate parent Asset records
        List<Asset>  assetsToInsert = new List<Asset>();
        List<String> assetKeyOrder  = new List<String>();
        Set<String>  skippedAssetKeys = new Set<String>();

        for (String compositeKey : assetKeyToSerials.keySet()) {
            Integer         lineIdx     = assetKeyToLineIdx.get(compositeKey);
            LineItemWrapper ln          = lines[lineIdx];
            String productName = String.isNotBlank(ln.miscReference)? ln.miscReference : (String.isNotBlank(ln.partId) ? ln.partId : '-');
            Map<String, Object> assetFieldMap = new Map<String, Object>{
                'Order__c'  => orderId,
                'AccountId' => accountId
            };

            List<String> missingAssetFields = getMissingFields(assetFieldMap);
            if (!missingAssetFields.isEmpty()) {
                String errMsg = 'Required field(s) missing: ' + String.join(missingAssetFields, ', ');
                logs.add(createLog('Asset', compositeKey, 'FAILED', errMsg));

                for (String serial : assetKeyToSerials.get(compositeKey)) {
                    Integer     sLineIdx = serialToLineIndex.get(serial);
                    AssetResult ar       = new AssetResult();
                    ar.serialNumber      = serial;
                    ar.status            = 'FAILED';
                    ar.errorCode         = 'ERR-AST-VAL-001';
                    ar.errorMessage = errMsg;
                    lineResults[sLineIdx].assets.add(ar);
                    lineResults[sLineIdx].status = 'FAILED';
                }
                skippedAssetKeys.add(compositeKey);
                hasAssetOrALIError = true;
                continue;
            }

            Asset ast = new Asset();

            ast.External_Asset_Key__c = compositeKey;
            ast.Name                  = productName;
            ast.Product_Name__c       = ln.miscReference;
            ast.AccountId             = accountId;
            ast.Account_CID__c        = customerId;
            ast.Order__c              = orderId;
            ast.Part_ID__c            = ln.partId;
            ast.End_User__c           = endUser;
            ast.CurrencyIsoCode       = currencyCode;
            ast.Quantity              = assetKeyToSerials.get(compositeKey).size();

            assetsToInsert.add(ast);
            assetKeyOrder.add(compositeKey);
        }

        Map<String, Id> keyToAssetId = new Map<String, Id>();

        if (!assetsToInsert.isEmpty()) {
            try {
                List<Database.SaveResult> assetResults =
                    Database.insert(assetsToInsert, false);

                for (Integer i = 0; i < assetResults.size(); i++) {
                    Database.SaveResult ur  = assetResults[i];
                    Asset               ast = assetsToInsert[i];
                    String              key = assetKeyOrder[i];

                    if (ur.isSuccess()) {
                        ast.Id = ur.getId();
                        keyToAssetId.put(key, ur.getId());
                        allImpactedAssetIds.add(ur.getId());
                        logs.add(createLog('Asset', String.valueOf(ur.getId()), 'CREATED', 'SUCCESS'));
                        } else {
                        List<String> errs = new List<String>();
                        for (Database.Error e : ur.getErrors()) errs.add(e.getMessage());
                        String errStr = String.join(errs, '; ');
                        logs.add(createLog('Asset', key, 'FAILED', errStr));
                         Integer failedLineIdx = assetKeyToLineIdx.get(key);

                        for (String serial : assetKeyToSerials.get(key)) {
                            AssetResult ar = new AssetResult();
                            ar.serialNumber = serial;
                            ar.status = 'FAILED';
                            ar.errorCode = 'ERR-AST-001';
                            ar.errorMessage = errStr;

                            lineResults[failedLineIdx].assets.add(ar);
                        }

                        lineResults[failedLineIdx].status = 'FAILED';
                        hasAssetOrALIError = true;
                    }
                }
            } catch (Exception insertEx) {
                logs.add(createLog('Asset', erpOrderId, 'FAILED',
                    'Asset insert exception: ' + insertEx.getMessage()));
                hasAssetOrALIError = true;
                return true;
            }
        }

        // STEP G: Build ALI records
        List<Asset_Line_Item__c> alisToInsert               = new List<Asset_Line_Item__c>();
        Map<String, Integer>     serialToLineIdxForResponse  = new Map<String, Integer>(serialToLineIndex);

        for (String serial : serialToWrapper.keySet()) {
            Integer         lineIdx      = serialToLineIndex.get(serial);
            LineItemWrapper ln           = lines[lineIdx];
            AssetWrapper    aw           = serialToWrapper.get(serial);
            String          compositeKey = erpOrderId + '_' + ln.lineNo;

            if (skippedAssetKeys.contains(compositeKey)) {
                serialToLineIdxForResponse.remove(serial);
                continue;
            }

            Id parentAssetId = keyToAssetId.get(compositeKey);
            if (parentAssetId == null) {
                String parentErrMsg = 'Parent Asset insert failed for key: ' + compositeKey;
                logs.add(createLog('Asset_Line_Item__c', serial, 'FAILED', parentErrMsg));
                AssetResult ar  = new AssetResult();
                ar.serialNumber = serial;
                ar.status       = 'FAILED';
                ar.errorMessage = 'Parent Asset could not be created/found';
                lineResults[lineIdx].assets.add(ar);
                lineResults[lineIdx].status = 'FAILED';
                serialToLineIdxForResponse.remove(serial);
                hasAssetOrALIError = true;
                continue;
            }

            Map<String, Object> aliFieldMap = new Map<String, Object>{
                'Asset__c'        => parentAssetId,
                'Account__c'      => accountId,
                'Order__c'        => orderId,
                'SerialNumber__c' => serial
            };

            List<String> missingALIFields = getMissingFields(aliFieldMap);
            if (!missingALIFields.isEmpty()) {
                String errMsg = 'Required field(s) missing: ' + String.join(missingALIFields, ', ');
                logs.add(createLog('Asset_Line_Item__c', serial, 'FAILED', errMsg));
                AssetResult ar  = new AssetResult();
                ar.serialNumber = serial;
                ar.status       = 'FAILED';
                ar.errorCode    = 'ERR-ALI-VAL-001';
                ar.errorMessage = errMsg;
                lineResults[lineIdx].assets.add(ar);
                lineResults[lineIdx].status = 'FAILED';
                serialToLineIdxForResponse.remove(serial);
                hasAssetOrALIError = true;
                continue;
            }

            Asset_Line_Item__c ali = new Asset_Line_Item__c();
            ali.SerialNumber__c    = serial;
            ali.Asset__c           = parentAssetId;
            ali.Account__c         = accountId;
            ali.Order__c           = orderId;

            ali.Ship_Date__c           = parseDate(aw.deviceShipDate);
            ali.Warranty_Start_Date__c = parseDate(aw.warrantyStartDate);
            ali.Warranty_End_Date__c   = parseDate(aw.deviceWarrantyEndDate);
            ali.Account_CID__c         = customerId;
            ali.End_User__c            = endUser;
            ali.Part_ID__c             = aw.devicePartId;
            ali.CurrencyIsoCode        = currencyCode;

            String partIdStr = String.isNotBlank(aw.devicePartId) ? aw.devicePartId : '';
            String serialStr = String.isNotBlank(serial) ? serial : '';
            String compKey = (erpOrderId.trim() + '|' + partIdStr.trim() + '|' + serialStr.trim()).toUpperCase();
            if (oldALIMap.containsKey(compKey)) {
                Asset_Line_Item__c oldAli = oldALIMap.get(compKey);
                ali.End_User_Account__c   = oldAli.End_User_Account__c;
                ali.Reason__c             = oldAli.Reason__c;
                ali.Recalled__c           = oldAli.Recalled__c;
            } else {
                ali.End_User_Account__c   = null;
                ali.Reason__c             = null;
                ali.Recalled__c           = false;
            }

            alisToInsert.add(ali);
        }

        Map<String, Boolean> serialInsertSuccess = new Map<String, Boolean>();
        Map<String, String>  serialInsertStatus  = new Map<String, String>();
        Map<String, String>  serialInsertError   = new Map<String, String>();

        if (!alisToInsert.isEmpty()) {
            try {
                List<Database.SaveResult> aliResults =
                    Database.insert(alisToInsert, false);

                for (Integer i = 0; i < aliResults.size(); i++) {
                    Database.SaveResult   ur     = aliResults[i];
                    Asset_Line_Item__c    ali    = alisToInsert[i];
                    String                serial = ali.SerialNumber__c;

                    if (ur.isSuccess()) {
                        ali.Id = ur.getId();
                        serialInsertSuccess.put(serial, true);
                        serialInsertStatus.put(serial, 'CREATED');
                        logs.add(createLog('Asset_Line_Item__c', serial, 'CREATED', 'SUCCESS'));
                       } else {
                        List<String> errs = new List<String>();
                        for (Database.Error e : ur.getErrors()) errs.add(e.getMessage());
                        String errMsg = String.join(errs, '; ');
                        serialInsertSuccess.put(serial, false);
                        serialInsertError.put(serial, errMsg);
                        logs.add(createLog('Asset_Line_Item__c', serial, 'FAILED', errMsg));
                        //createPayload(serial, 'ERROR', 'AssetLineItem', errMsg);

                        Integer     li = serialToLineIndex.get(serial);
                        AssetResult ar = new AssetResult();
                        ar.serialNumber = serial;
                        ar.status       = 'FAILED';
                        ar.errorMessage = errMsg;
                        lineResults[li].assets.add(ar);
                        lineResults[li].status = 'FAILED';
                        serialToLineIdxForResponse.remove(serial);
                        hasAssetOrALIError = true;
                    }
                }
            } catch (Exception insertEx) {
                logs.add(createLog('Asset_Line_Item__c', erpOrderId, 'FAILED',
                    'ALI insert exception: ' + insertEx.getMessage()));
               // createPayload(erpOrderId, 'ERROR', 'AssetLineItem', 'ALI insert exception: ' + insertEx.getMessage());
                hasAssetOrALIError = true;
                return true;
            }
        }

        // STEP H: Recalculate Quantity on ALL impacted parent Assets
        if (!allImpactedAssetIds.isEmpty()) {
            try {
                Map<Id, Integer> assetIdToALICount = new Map<Id, Integer>();
                for (AggregateResult ar : [
                    SELECT Asset__c, COUNT(Id) cnt
                    FROM Asset_Line_Item__c
                    WHERE Asset__c IN :allImpactedAssetIds
                    GROUP BY Asset__c
                ]) {
                    assetIdToALICount.put((Id) ar.get('Asset__c'), (Integer) ar.get('cnt'));
                }

                List<Asset> assetsToUpdateQty = new List<Asset>();
                for (Id assetId : allImpactedAssetIds) {
                    Integer count = assetIdToALICount.containsKey(assetId)
                        ? assetIdToALICount.get(assetId) : 0;
                    assetsToUpdateQty.add(new Asset(Id = assetId, Quantity = count));
                }
                if (!assetsToUpdateQty.isEmpty()) Database.update(assetsToUpdateQty, false);
            } catch (Exception qtyEx) {
                logs.add(createLog('Asset', erpOrderId, 'FAILED',
                    'Asset quantity recalculation failed: ' + qtyEx.getMessage()));
                //createPayload(erpOrderId, 'ERROR', 'Asset', 'Asset quantity recalculation failed: ' + qtyEx.getMessage());
                hasAssetOrALIError = true;
                return true;
            }
        }

        // STEP I: Populate AssetResult on LineItemResult for response

        for (String serial : serialToWrapper.keySet()) {
            Boolean success = serialInsertSuccess.containsKey(serial) && serialInsertSuccess.get(serial);
            if (!success) {
                hasAssetOrALIError = true;
                break;
            }
        }
        // Also flag error when skipped asset keys exist (missing required fields)
        if (!skippedAssetKeys.isEmpty()) hasAssetOrALIError = true;

        for (String serial : serialToLineIdxForResponse.keySet()) {
            if (!serialInsertSuccess.containsKey(serial) || !serialInsertSuccess.get(serial)) continue;

            Integer     li = serialToLineIdxForResponse.get(serial);
            AssetResult ar = new AssetResult();
            ar.serialNumber = serial;
            ar.status       = serialInsertStatus.get(serial);
            lineResults[li].assets.add(ar);
        }

        return hasAssetOrALIError;
    }

    // =============================================
    // SCENARIO 4.3 — PartId present, no Asset JSON
    // =============================================
    private static Boolean processNonSerializedAssetsWithPart(
        List<LineItemWrapper>    lines,
        List<Integer>            lineIndexes,
        Id                       orderId,
        String                   erpOrderId,
        Id                       accountId,
        String                   customerId,
        String                   endUser,
        List<LineItemResult>     lineResults,
        List<Integration_Log__c> logs,
        String                   currencyCode
    ) {
        if (lineIndexes.isEmpty()) return false;

        List<Asset>   toInsert          = new List<Asset>();
        List<Integer> insertLineIndexes = new List<Integer>();

        for (Integer idx : lineIndexes) {
            LineItemWrapper ln = lines[idx];

            if (String.isBlank(ln.partId)) {
                logs.add(createLog('Asset', 'MISSING_PART_ID', 'FAILED',
                    'partId is blank on scenario 4.3 line ' + ln.lineNo));
                AssetResult ar  = new AssetResult();
                ar.status       = 'FAILED';
                ar.errorMessage = 'partId is blank';
                lineResults[idx].assets.add(ar);
                lineResults[idx].status = 'FAILED';
                //continue;
                return true;
            }

            String productName = String.isNotBlank(ln.miscReference) ? ln.miscReference : (String.isNotBlank(ln.partId) ? ln.partId : '-');

            Map<String, Object> assetFieldMap = new Map<String, Object>{
                'Order__c'  => orderId,
                'AccountId' => accountId
            };

            List<String> missingFields = getMissingFields(assetFieldMap);
            if (!missingFields.isEmpty()) {
                String errMsg = 'Required field(s) missing: ' + String.join(missingFields, ', ');
                logs.add(createLog('Asset', erpOrderId + '_' + ln.lineNo, 'FAILED', errMsg));
                AssetResult ar  = new AssetResult();
                ar.status       = 'FAILED';
                ar.errorCode    = 'ERR-AST-VAL-001';
                ar.errorMessage = errMsg;
                lineResults[idx].assets.add(ar);
                lineResults[idx].status = 'FAILED';
                //continue;
                return true;
            }

            String  externalKey = erpOrderId + '_' + ln.lineNo;
            Asset   ast         = new Asset();

            ast.External_Asset_Key__c = externalKey;
            ast.Name                  = productName;
            ast.AccountId             = accountId;
            ast.Account_CID__c        = customerId;
            ast.Order__c              = orderId;
            ast.Part_ID__c            = ln.partId;
            ast.Product_Name__c       = ln.miscReference;
            ast.End_User__c           = endUser;
            ast.Quantity              = parseInteger(ln.quantity);
            ast.CurrencyIsoCode       = currencyCode;

            toInsert.add(ast);
            insertLineIndexes.add(idx);
        }

        if (!toInsert.isEmpty()) {
            try {
                List<Database.SaveResult> results =
                    Database.insert(toInsert, false);

                for (Integer i = 0; i < results.size(); i++) {
                    Database.SaveResult ur      = results[i];
                    Integer             lineIdx = insertLineIndexes[i];
                    Asset               ast     = toInsert[i];
                    AssetResult         ar      = new AssetResult();

                    if (ur.isSuccess()) {
                        ast.Id    = ur.getId();
                        ar.status = 'CREATED';
                        logs.add(createLog('Asset', String.valueOf(ur.getId()), 'CREATED', 'SUCCESS'));
                       // createPayload(String.valueOf(ur.getId()), 'SUCCESS', 'Asset', null);
                    } else {
                        List<String> errs = new List<String>();
                        for (Database.Error e : ur.getErrors()) errs.add(e.getMessage());
                        ar.status       = 'FAILED';
                        ar.errorMessage = String.join(errs, '; ');
                        logs.add(createLog('Asset', lines[lineIdx].partId, 'FAILED', ar.errorMessage));
                        //createPayload(lines[lineIdx].partId, 'ERROR', 'Asset', ar.errorMessage);
                        lineResults[lineIdx].status = 'FAILED';
                    }
                    lineResults[lineIdx].assets.add(ar);
                }
            } catch (Exception insertEx) {
                logs.add(createLog('Asset', erpOrderId, 'FAILED',
                    'Non-serialized asset insert exception: ' + insertEx.getMessage()));
                //createPayload(erpOrderId, 'ERROR', 'Asset', 'Non-serialized asset insert exception: ' + insertEx.getMessage());
                return true;
            }
        }

        // Check if any asset on this batch failed
        Boolean hasError = false;
        for (Integer idx : lineIndexes) {
            for (AssetResult ar : lineResults[idx].assets) {
                if (ar.status == 'FAILED') {
                    hasError = true;
                    break;
                }
            }
            if (hasError) break;
        }
        return hasError;
    }

    // =============================================
    // SCENARIO 4.4 — No PartId, no Asset JSON
    // =============================================
    private static Boolean processGenericAssetsWithoutPart(
        List<LineItemWrapper>    lines,
        List<Integer>            lineIndexes,
        Id                       orderId,
        String                   erpOrderId,
        Id                       accountId,
        String                   customerId,
        String                   endUser,
        List<LineItemResult>     lineResults,
        List<Integration_Log__c> logs,
        String                   currencyCode
    ) {
        if (lineIndexes.isEmpty()) return false;

        List<Asset>   toInsert          = new List<Asset>();
        List<Integer> insertLineIndexes = new List<Integer>();

        for (Integer idx : lineIndexes) {
            LineItemWrapper ln = lines[idx];

            Map<String, Object> assetFieldMap = new Map<String, Object>{
                'Order__c'  => orderId,
                'AccountId' => accountId
            };

            List<String> missingFields = getMissingFields(assetFieldMap);
            if (!missingFields.isEmpty()) {
                String errMsg = 'Required field(s) missing: ' + String.join(missingFields, ', ');
                logs.add(createLog('Asset', erpOrderId + '_' + ln.lineNo, 'FAILED', errMsg));
                AssetResult ar  = new AssetResult();
                ar.status       = 'FAILED';
                ar.errorCode    = 'ERR-AST-VAL-001';
                ar.errorMessage = errMsg;
                lineResults[idx].assets.add(ar);
                lineResults[idx].status = 'FAILED';
                //continue;
                return true;
            }

            Asset ast                 = new Asset();
            ast.External_Asset_Key__c = erpOrderId + '_' + ln.lineNo;
            ast.Name                  = String.isNotBlank(ln.miscReference)? ln.miscReference : '-';
            ast.Product_Name__c       = ln.miscReference;
            ast.AccountId             = accountId;
            ast.Account_CID__c        = customerId;
            ast.Order__c              = orderId;
            ast.End_User__c           = endUser;
            ast.Quantity              = parseInteger(ln.quantity);
            ast.CurrencyIsoCode       = currencyCode;

            toInsert.add(ast);
            insertLineIndexes.add(idx);
        }

        if (!toInsert.isEmpty()) {
            try {
                List<Database.SaveResult> results =
                    Database.insert(toInsert, false);

                for (Integer i = 0; i < results.size(); i++) {
                    Database.SaveResult ur      = results[i];
                    Integer             lineIdx = insertLineIndexes[i];
                    Asset               ast     = toInsert[i];
                    AssetResult         ar      = new AssetResult();

                    if (ur.isSuccess()) {
                        ast.Id    = ur.getId();
                        ar.status = 'CREATED';
                        logs.add(createLog('Asset', String.valueOf(ur.getId()), 'CREATED', 'SUCCESS'));
                        //createPayload(String.valueOf(ur.getId()), 'SUCCESS', 'Asset', null);
                    } else {
                        List<String> errs = new List<String>();
                        for (Database.Error e : ur.getErrors()) errs.add(e.getMessage());
                        ar.status       = 'FAILED';
                        ar.errorMessage = String.join(errs, '; ');
                        logs.add(createLog('Asset', ast.External_Asset_Key__c, 'FAILED', ar.errorMessage));
                        //createPayload(ast.External_Asset_Key__c, 'ERROR', 'Asset', ar.errorMessage);
                        lineResults[lineIdx].status = 'FAILED';
                    }
                    lineResults[lineIdx].assets.add(ar);
                }
            } catch (Exception insertEx) {
                logs.add(createLog('Asset', erpOrderId, 'FAILED',
                    'Generic asset insert exception: ' + insertEx.getMessage()));
               // createPayload(erpOrderId, 'ERROR', 'Asset', 'Generic asset insert exception: ' + insertEx.getMessage());
                return true;
            }
        }

        // Check if any asset on this batch failed
        Boolean hasError = false;
        for (Integer idx : lineIndexes) {
            for (AssetResult ar : lineResults[idx].assets) {
                if (ar.status == 'FAILED') {
                    hasError = true;
                    break;
                }
            }
            if (hasError) break;
        }
        return hasError;
    }

    // =============================================
    // HTTP DELETE
    // =============================================
    @HttpDelete
    global static ERPResponse doDelete() {

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;

        List<ResultWrapper>      results      = new List<ResultWrapper>();
        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c>       auditLogs    = new List<Audit_Log__c>();

        try {
            String  body        = req.requestBody != null ? req.requestBody.toString().trim() : '';
            Boolean isALIDelete = String.isNotBlank(body) && body.contains('serialNumbers');

            if (isALIDelete) {
                // ── ALI delete path ──────────────────────────────────────────
                ALIDeleteRequest deleteReq;
                try {
                    deleteReq = (ALIDeleteRequest) JSON.deserialize(body, ALIDeleteRequest.class);
                } catch (Exception parseEx) {
                    res.statusCode = 400;
                    return error(res, 400, 'ERR-DEL-001',
                        'Invalid request body. Expected: { "serialNumbers": [...] }');
                }

                if (deleteReq == null
                        || deleteReq.serialNumbers == null
                        || deleteReq.serialNumbers.isEmpty()) {
                    res.statusCode = 400;
                    return error(res, 400, 'ERR-DEL-001',
                        'serialNumbers list is required and must not be empty.');
                }

                Set<String> uniqueSerials = new Set<String>();
                for (String s : deleteReq.serialNumbers) {
                    if (String.isNotBlank(s)) uniqueSerials.add(s.trim());
                }

                if (uniqueSerials.isEmpty()) {
                    res.statusCode = 400;
                    return error(res, 400, 'ERR-DEL-001', 'No valid (non-blank) serial numbers provided.');
                }

                Map<String, Asset_Line_Item__c> aliBySerial = new Map<String, Asset_Line_Item__c>();
                try {
                    for (Asset_Line_Item__c ali : [
                        SELECT Id, SerialNumber__c, Asset__c
                        FROM Asset_Line_Item__c
                        WHERE SerialNumber__c IN :uniqueSerials
                    ]) {
                        aliBySerial.put(ali.SerialNumber__c, ali);
                    }
                } catch (Exception queryEx) {
                    res.statusCode = 500;
                    return error(res, 500, 'ERR-DEL-001',
                        'ALI query failed: ' + queryEx.getMessage());
                }

                List<Asset_Line_Item__c> toDelete        = new List<Asset_Line_Item__c>();
                Set<Id>                  affectedAssetIds = new Set<Id>();
                List<ALIDeleteResult>    deleteResults    = new List<ALIDeleteResult>();

                for (String serial : uniqueSerials) {
                    ALIDeleteResult dr = new ALIDeleteResult();
                    dr.serialNumber    = serial;

                    if (!aliBySerial.containsKey(serial)) {
                        dr.status  = 'NOT_FOUND';
                        dr.message = 'No Asset Line Item found for serial number: ' + serial;
                        logsToInsert.add(createLog('Asset_Line_Item__c', serial, 'NOT_FOUND', 'No record found'));
                    } else {
                        Asset_Line_Item__c ali = aliBySerial.get(serial);
                        toDelete.add(ali);
                        if (ali.Asset__c != null) affectedAssetIds.add(ali.Asset__c);
                        dr.status = 'PENDING';
                    }
                    deleteResults.add(dr);
                }

                if (!toDelete.isEmpty()) {
                    try {
                        List<Database.DeleteResult> dbResults = Database.delete(toDelete, false);

                        Map<String, Boolean> serialDeleteSuccess = new Map<String, Boolean>();
                        Map<String, String>  serialDeleteError   = new Map<String, String>();

                        for (Integer i = 0; i < dbResults.size(); i++) {
                            Database.DeleteResult dr  = dbResults[i];
                            Asset_Line_Item__c    ali = toDelete[i];
                            String serial = ali.SerialNumber__c;

                            if (dr.isSuccess()) {
                                serialDeleteSuccess.put(serial, true);
                                logsToInsert.add(createLog('Asset_Line_Item__c', serial, 'DELETED', 'SUCCESS'));
                                 } else {
                                List<String> errs = new List<String>();
                                for (Database.Error e : dr.getErrors()) errs.add(e.getMessage());
                                String errMsg = String.join(errs, '; ');
                                serialDeleteSuccess.put(serial, false);
                                serialDeleteError.put(serial, errMsg);
                                if (ali.Asset__c != null) affectedAssetIds.add(ali.Asset__c);
                                logsToInsert.add(createLog('Asset_Line_Item__c', serial, 'FAILED', errMsg));
                                }
                        }

                        for (ALIDeleteResult dr : deleteResults) {
                            if (dr.status != 'PENDING') continue;
                            dr.status  = (serialDeleteSuccess.containsKey(dr.serialNumber)
                                          && serialDeleteSuccess.get(dr.serialNumber))
                                         ? 'DELETED' : 'FAILED';
                            dr.message = dr.status == 'FAILED' ? serialDeleteError.get(dr.serialNumber) : null;
                        }
                    } catch (Exception delEx) {
                        logsToInsert.add(createLog('Asset_Line_Item__c', 'BULK', 'FAILED',
                            'ALI delete exception: ' + delEx.getMessage()));
                       }
                }

                if (!affectedAssetIds.isEmpty()) {
                    try {
                        Map<Id, Integer> assetIdToCount = new Map<Id, Integer>();
                        for (AggregateResult ar : [
                            SELECT Asset__c, COUNT(Id) cnt
                            FROM Asset_Line_Item__c
                            WHERE Asset__c IN :affectedAssetIds
                            GROUP BY Asset__c
                        ]) {
                            assetIdToCount.put((Id) ar.get('Asset__c'), (Integer) ar.get('cnt'));
                        }

                        List<Asset> assetsToUpdate = new List<Asset>();
                        for (Id assetId : affectedAssetIds) {
                            Integer remaining = assetIdToCount.containsKey(assetId)
                                ? assetIdToCount.get(assetId) : 0;
                            assetsToUpdate.add(new Asset(Id = assetId, Quantity = remaining));
                        }
                        if (!assetsToUpdate.isEmpty()) Database.update(assetsToUpdate, false);
                    } catch (Exception qtyEx) {
                        logsToInsert.add(createLog('Asset', 'BULK', 'FAILED',
                            'Quantity recalculation failed: ' + qtyEx.getMessage()));
                       // createPayload('BULK_ALI_DELETE', 'ERROR', 'Asset', 'Quantity recalculation failed: ' + qtyEx.getMessage());
                    }
                }

                safeInsertLogs(logsToInsert);

                Boolean             overallSuccess  = true;
                List<ResultWrapper> responseResults = new List<ResultWrapper>();

                for (ALIDeleteResult dr : deleteResults) {
                    ResultWrapper rw = new ResultWrapper(
                        dr.serialNumber,
                        dr.status,
                        null,
                        (dr.status == 'FAILED' || dr.status == 'NOT_FOUND') ? dr.message : null
                    );
                    if (dr.status == 'FAILED') overallSuccess = false;
                    responseResults.add(rw);
                }

                return new ERPResponse(overallSuccess, responseResults);

            } else {
                // ── Order delete path ────────────────────────────────────────
                String urlOrderId = req.requestURI.substringAfterLast('/');
                String idsParam   = String.isNotBlank(urlOrderId) && !urlOrderId.contains('order')
                                    ? urlOrderId
                                    : req.params.get('ids');
                System.debug('Order Id' +idsParam);

                if (String.isBlank(idsParam)) {
                    res.statusCode = 400;
                    return error(res, 400, 'ERR-DEL-002',
                        'ids parameter or ERP Order ID in URL is required');
                }

                Set<String> orderIds = new Set<String>(idsParam.split(','));

                Map<String, Order__c> ordMap = new Map<String, Order__c>();
                try {
                    for (Order__c ord : [
                        SELECT Id, ERP_Order_ID__c
                        FROM Order__c
                        WHERE ERP_Order_ID__c IN :orderIds
                    ]) {
                        ordMap.put(ord.ERP_Order_ID__c, ord);
                    }
                } catch (Exception queryEx) {
                    res.statusCode = 500;
                    return error(res, 500, 'ERR-ORD-005',
                        'Order query failed: ' + queryEx.getMessage());
                }

                List<Order__c> toDelete = new List<Order__c>();
                for (String orderId : orderIds) {
                    if (!ordMap.containsKey(orderId)) {
                        String errMsg = '[orderId: ' + orderId + '] — Order not found';
                        ResultWrapper rw = new ResultWrapper(orderId, 'FAILED', null, errMsg);
                        rw.errorCode = 'ERR-DEL-003';
                        results.add(rw);
                        logsToInsert.add(createLog('Order', orderId, 'FAILED', errMsg));
                        continue;
                    }
                    toDelete.add(ordMap.get(orderId));
                    auditLogs.add(new Audit_Log__c(
                        Record_Type__c = 'Order',
                        External_Id__c = orderId,
                        Message__c     = 'Hard Deleted via API'
                    ));
                    results.add(new ResultWrapper(orderId, 'DELETED', null, null));
                    logsToInsert.add(createLog('Order', orderId, 'DELETED', 'SUCCESS'));
                    }

                if (!toDelete.isEmpty()) {
                    // ── Step 1: Delete Assets linked to these Orders ─────────
                    // Asset_Line_Item__c auto-deletes (master-detail child of Asset)
                    // Order_Product__c auto-deletes (master-detail child of Order__c)
                    Set<Id> sfOrderIds = new Set<Id>();
                    for (Order__c ord : toDelete) {
                        sfOrderIds.add(ord.Id);
                    }
 
                    List<Asset> assetsToDelete = [
                        SELECT Id
                        FROM   Asset
                        WHERE  Order__c IN :sfOrderIds
                    ];
 
                    if (!assetsToDelete.isEmpty()) {
                        try {
                            delete assetsToDelete;
                            logsToInsert.add(createLog(
                                'Asset', idsParam, 'DELETED',
                                assetsToDelete.size() + ' Asset(s) deleted'
                            ));
                        } catch (DmlException astEx) {
                            for (ResultWrapper rw : results) {
                                if (rw.status == 'DELETED') {
                                    rw.status    = 'FAILED';
                                    rw.errorCode = 'ERR-DEL-004';
                                    rw.error     = 'Asset delete failed: ' + astEx.getMessage();
                                }
                            }
                            logsToInsert.add(createLog('Asset', idsParam, 'FAILED',
                                'Asset delete failed: ' + astEx.getMessage()));
                            safeInsertLogs(logsToInsert);
                            res.statusCode = 500;
                            return new ERPResponse(false, results);
                        }
                    }
 
                    // ── Step 2: Delete Orders (Order Products cascade automatically) ──
                    try {
                        delete toDelete;
                    } catch (DmlException delEx) {
                        for (ResultWrapper rw : results) {
                            if (rw.status == 'DELETED') {
                                rw.status = 'FAILED';
                                rw.error  = delEx.getMessage();
                            }
                        }
                        logsToInsert.add(createLog('Order', 'BULK', 'FAILED',
                            'Order delete failed: ' + delEx.getMessage()));
                         }
                }

                safeInsertLogs(logsToInsert);

                if (!auditLogs.isEmpty()) {
                    try {
                        insert auditLogs;
                    } catch (Exception logEx) {
                        System.debug('ERR-LOG-001 — Audit_Log__c write failed: ' + logEx.getMessage());
                    }
                }

                Boolean isSuccess = true;
                for (ResultWrapper r : results) {
                    if (r.status == 'FAILED') { isSuccess = false; break; }
                }
                return new ERPResponse(isSuccess, results);
            }

        } catch (Exception e) {
            res.statusCode = 500;
            String delErrMsg = 'Unexpected error during Order sync — ' + e.getTypeName() + ': ' + e.getMessage();
             return error(res, 500, 'ERR-ORD-005', delErrMsg);
        }
    }

    // =============================================
    // HELPER — Create Payload_Object__c record
    // =============================================
    private static void createPayload(String body, String status, String objectType, String jsonExec) {
        try {
            Payload_Object__c po    = new Payload_Object__c();
            po.JSON__c              = body;
            po.start_date__c        = Date.today();
            po.Status__c            = status;
            po.Object_Type__c       = objectType;
            po.JSONException_Message__c = jsonExec;
            insert po;
        } catch (Exception ex) {
            System.debug('ERR-PAY-001 — Payload_Object__c write failed: ' + ex.getMessage());
        }
    }

    // =============================================
    // HELPER — Safe log insert with ERR-LOG-001 fallback
    // =============================================
    private static void safeInsertLogs(List<Integration_Log__c> logs) {
        if (logs == null || logs.isEmpty()) return;
        try {
            insert logs;
        } catch (Exception logEx) {
            System.debug('ERR-LOG-001 — Integration_Log__c write failed: ' + logEx.getMessage());
        }
    }

    // =============================================
    // HELPER — getMissingFields
    // =============================================
    private static List<String> getMissingFields(Map<String, Object> fieldMap) {
        List<String> missing = new List<String>();
        for (String field : fieldMap.keySet()) {
            Object val = fieldMap.get(field);
            if (val == null || String.valueOf(val).trim() == '') {
                missing.add(field);
            }
        }
        return missing;
    }

    // =============================================
    // HELPER — Clean miscReference for product lookup
    // =============================================
    private static Map<String, String> cleanMiscReferenceForProduct(String miscReference) {
        Map<String, String> result = new Map<String, String>{
            'cleanedName' => null,
            'suffix'      => null
        };

        if (String.isBlank(miscReference)) return result;

        String       cleaned  = miscReference.trim();
        List<String> suffixes = new List<String>{ 'LS2', 'ARM', 'DXD' };

        if (cleaned.length() >= 3) {
            String last3 = cleaned.substring(cleaned.length() - 3).toUpperCase();
            if (suffixes.contains(last3)) {
                result.put('suffix', last3);
                cleaned = cleaned.substring(0, cleaned.length() - 3).trim();
            }
        }

        result.put('cleanedName', cleaned);
        return result;
    }

    // =============================================
    // HELPER — Integration Log factory
    // =============================================
    private static Integration_Log__c createLog(String type, String extId, String status, String msg) {
        return new Integration_Log__c(
            Object_Type__c = type,
            External_Id__c = extId,
            Status__c      = status,
            Message__c     = msg
        );
    }

    // =============================================
    // HELPER — Parse primitives
    // =============================================
    private static Decimal parseDecimal(String val) {
        if (String.isBlank(val)) return null;
        try { return Decimal.valueOf(val); } catch (Exception e) { return null; }
    }

    private static Integer parseInteger(String val) {
        if (String.isBlank(val)) return null;
        try {
            return Integer.valueOf(Decimal.valueOf(val).round(System.RoundingMode.HALF_UP));
        } catch (Exception e) { return null; }
    }

    public static Datetime parseDateTime(String val) {
        if (String.isBlank(val)) return null;
        if (val.contains('.')) val = val.substring(0, val.indexOf('.'));
        try { return Datetime.valueOf(val); } catch (Exception e) { return null; }
    }

    private static Date parseDate(String s) {
        if (String.isBlank(s)) return null;
        try { return Datetime.valueOf(s).date(); } catch (Exception e) { return null; }
    }

    // =============================================
    // HELPER — Error response
    // =============================================
    private static ERPResponse error(RestResponse r, Integer code, String errorCode, String message) {
        r.statusCode = code;
        ResultWrapper rw = new ResultWrapper(null, 'FAILED', null, message);
        rw.errorCode = errorCode;
        return new ERPResponse(false, new List<ResultWrapper>{ rw });
    }

    // =============================================
    // HELPER — Build Order__c from payload
    // =============================================
    private static Order__c buildOrder(SalesOrderWrapper so, AddressWrapper addr, Id accountId) {
        return new Order__c(
            ERP_Order_ID__c               = so.orderId,
            Site_ID__c                    = so.siteId,
            Account_CID__c                = so.customerId,
            Purchase_Order_Number__c      = String.isNotBlank(so.customerPO) ? so.customerPO : null,
            Order_End_Date__c             = parseDateTime(so.orderDate),
            Desired_Ship_Date__c          = parseDateTime(so.desiredShipDate),
            Promise_Ship_Date__c          = parseDateTime(so.promiseShipDate),
            Payment_Terms__c              = so.monetoryTerms,
            Monetory_Currency_ID__c       = so.monetoryCurrencyId,
            CurrencyIsoCode               = (so.monetoryCurrencyId == 'CDN') ? 'CAD' : so.monetoryCurrencyId,
            Carrier__c                    = so.carrierId,
            Shipping_Method__c            = String.isNotBlank(so.shipVia) ? so.shipVia : null,
            Ship_Charge_Account__c        = so.shipChargeAcct,
            Territory__c                  = String.isNotBlank(so.territory) ? so.territory : null,
            Entered_By__c                 = so.enteredBy,
            Credit_Limit__c               = so.creditLimit,
            Credit_Balance__c             = parseDecimal(so.creditBalance),
            Warranty__c                   = String.isNotBlank(so.warrantyMonths) ? parseDecimal(so.warrantyMonths) : null,
            Order_Specifications_Notes__c = String.isNotBlank(so.orderSpecifications) ? so.orderSpecifications : null,
            ContactId__c                  = so.contactId,
            Contact_First_Name__c         = String.isNotBlank(so.contactFirstName) ? so.contactFirstName : null,
            Contact_Last_Name__c          = String.isNotBlank(so.contactLastName) ? so.contactLastName : null,
            Contact_Middle_Name__c        = so.contactmiddleName,
            Contact_Salutation__c         = so.contactSalutation,
            Contact_Title__c              = so.contactPosition,
            Contact_Phone__c              = so.contactPhone,
            Contact_Mobile__c             = String.isNotBlank(so.contactMobile) ? so.contactMobile : null,
            Contact_Ext__c                = so.contactPhoneExt,
            //Contact_Email__c              = String.isNotBlank(so.contactEmail) ? extractEmail(so.contactEmail) : null,
            Status__c                     = mapOrderStatus(so.status),
            Credit_Status__c              = mapCreditStatus(so.creditStatus),
            Line_Total_USD__c             = parseDecimal(so.grandTotalUSD),
            ERP_Sales_Rep__c              = ERPAccountServiceAPI.getMappedSalesRepName(so.salesRep),
            Billing_Account__c            = accountId,
            End_User__c                   = String.isNotBlank(so.EndUser) ? so.EndUser : null,
            ERP_Last_Modified_Date__c     = parseDateTime(so.lastModifiedDate),
            Ship_To_Account__c            = so.shipToId,
            Billing_Street__c             = (addr != null && addr.billTo != null) ? addr.billTo.line1      : null,
            Billing_City__c               = (addr != null && addr.billTo != null) ? addr.billTo.city       : null,
            Billing_Country__c            = (addr != null && addr.billTo != null) ? addr.billTo.country    : null,
            Billing_Zip_Postal_Code__c    = (addr != null && addr.billTo != null) ? addr.billTo.postalCode : null,
            Shipping_Street__c            = (addr != null && addr.shipTo != null) ? addr.shipTo.line1      : null,
            Shipping_City__c              = (addr != null && addr.shipTo != null) ? addr.shipTo.city       : null,
            Shipping_Country__c           = (addr != null && addr.shipTo != null) ? addr.shipTo.country    : null,
            Shipping_Zip_Postal_Code__c   = (addr != null && addr.shipTo != null) ? addr.shipTo.postalCode : null
        );
    }

    // =============================================
    // MAPPING HELPERS
    // =============================================
    private static String mapOrderStatus(String erpStatus) {
        if (String.isBlank(erpStatus)) return null;
        switch on erpStatus.toUpperCase() {
            when 'H' { return 'ON HOLD'; }
            when 'X' { return 'CANCELLED'; }
            when 'F' { return 'FIRMED'; }
            when 'R' { return 'RELEASED'; }
            when 'C' { return 'COMPLETED'; }
            when else { return null; }
        }
    }

    private static String mapCreditStatus(String erpCredit) {
        if (String.isBlank(erpCredit)) return null;
        switch on erpCredit.toUpperCase() {
            when 'A' { return 'OK'; }
            when 'H' { return 'ON HOLD'; }
            when 'O' { return 'ORDERS ON HOLD'; }
            when 'S' { return 'SHIPMENTS ON HOLD'; }
            when else { return null; }
        }
    }

    public static String extractEmail(String rawValue) {

        if (String.isBlank(rawValue)) {
            return null;
        }

        String cleaned = rawValue.unescapeHtml4().unescapeHtml4();

        // Handle "Name <email@test.com>"
        if (cleaned.contains('>')) {
            cleaned = cleaned.substringBefore('>');

            if (cleaned.contains('<')) {
                cleaned = cleaned.substringAfterLast('<');
            } else if (cleaned.contains(' ')) {
                cleaned = cleaned.substringAfterLast(' ');
            }
        }

        cleaned = cleaned.replace('\'', '')
                        .replace('&#39', '')
                        .replace(';', '')
                        .replace('#', '')
                        .replace('mailto:', '')
                        .trim();

        if (cleaned.contains(' ')) {
            cleaned = cleaned.split(' ')[0];
        }

        // Ignore placeholder values
        Set<String> invalidValues = new Set<String>{
            'N/A', 'NA', 'NULL', 'NONE', '-', '--'
        };

        if (invalidValues.contains(cleaned.toUpperCase())) {
            return null;
        }

        // Validate email format
        Pattern pattern = Pattern.compile(
            '^[A-Za-z0-9._%+\\-]+@[A-Za-z0-9.\\-]+\\.[A-Za-z]{2,}$'
        );

        // If valid → return cleaned email
        if (pattern.matcher(cleaned).matches()) {
            return cleaned;
        }

        // If invalid → still store cleaned raw value
        return cleaned;
    }

    // =============================================
    // WRAPPERS
    // =============================================
    global class RootPayload {
        public SalesOrderWrapper     salesOrder;
        public AddressWrapper        address;
        public List<LineItemWrapper> lineItems;
        public List<ContactWrapper>  contacts;
    }

    global class SalesOrderWrapper {
        public String siteId;
        public String orderId;
        public String orderDate;
        public String customerId;
        public String customerPO;
        public String desiredShipDate;
        public String promiseShipDate;
        public String shipToId;
        public String status;
        public String shipVia;
        public String shipChargeAcct;
        public String carrierId;
        public String contactId;
        public String contactFirstName;
        public String contactLastName;
        public String contactPosition;
        public String contactSalutation;
        public String contactPhone;
        public String contactMobile;
        public String contactmiddleName;
        public String contactPhoneExt;
        public String contactEmail;
        public String monetoryTerms;
        public String monetoryCurrencyId;
        public String salesRep;
        public String territory;
        public String enteredBy;
        public String creditStatus;
        public String creditLimit;
        public String warrantyMonths;
        public String orderSpecifications;
        public String creditBalance;
        public String EndUser;
        public String grandTotalUSD;
        public String lastModifiedDate;
    }

    global class AddressWrapper {
        public BillToShipTo billTo;
        public BillToShipTo shipTo;
    }

    global class BillToShipTo {
        public String line1;
        public String city;
        public String country;
        public String postalCode;
    }

    global class LineItemWrapper {
        public String             lineNo;
        public String             quantity;
        public String             partId;
        public String             serviceChargeId;
        public String             miscReference;
        public String             uom;
        public String             unitPrice;
        public String             discountPercent;
        public String             netUnitPrice;
        public String             extension;
        public String             revenueAcctId;
        public String             revenueAcctDescr;
        public String             lineSpec;
        public String             shippedQty;
        public List<AssetWrapper> assets;
        public Boolean            isDeleted;
        public String             extensionWithDisc;
        public String             extensionWithDiscUSD;
        public String             extensionUSD;
    }

    global class AssetWrapper {
        public String deviceSerialNumber;
        public String deviceShipDate;
        public String devicePartId;
        public String deviceWarrantyEndDate;
        public String warrantyStartDate;
    }

    global class ContactWrapper {
        public String contactId;
        public String firstName;
        public String middleName;
        public String lastName;
        public String email;
        public String phone;
        public String phoneExt;
        public String mobile;
        public String salutation;
        public String position;
    }

    global class ERPResponse {
        public Boolean             success;
        public List<ResultWrapper> results;

        public ERPResponse(Boolean s, List<ResultWrapper> r) {
            success = s;
            results = r;
        }
    }

    global class ResultWrapper {
        public String               orderId;
        public String               status;
        public String               sfId;
        public String               errorCode;
        public String               error;
        public List<LineItemResult> lineItems;

        public ResultWrapper(String ordId, String stat, String id, String err) {
            orderId   = ordId;
            status    = stat;
            sfId      = id;
            error     = err;
            lineItems = new List<LineItemResult>();
        }
    }

    global class LineItemResult {
        public String            lineNo;
        public String            status;
        public String            errorCode;
        public String            error;
        public List<AssetResult> assets;

        public LineItemResult(String ln, String st, String err) {
            lineNo = ln;
            status = st;
            error  = err;
            assets = new List<AssetResult>();
        }
    }

    global class AssetResult {
        public String serialNumber;
        public String status;
        public String errorCode;
        public String errorMessage;
    }

    global class ALIDeleteRequest {
        public List<String> serialNumbers;
    }

    private class ALIDeleteResult {
        public String serialNumber;
        public String status;
        public String message;
    }
}