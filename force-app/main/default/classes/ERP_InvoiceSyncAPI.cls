@RestResource(urlMapping='/erp/invoice/*')
global with sharing class ERP_InvoiceSyncAPI {

    // ─── Response Envelope ────────────────────────────────────────────────────

    global class ApiResponse {
        public Boolean            success;
        public String             message;
        public Integer            httpStatus;
        public String             errorCode;
        public List<InvoiceResult> invoiceResults;

        ApiResponse(Boolean s, String msg, Integer status) {
            this.success  = s;
            this.message  = msg;
            this.httpStatus = status;
        }
    }

    global class InvoiceResult {
        public String             invoiceId;
        public String             status;       // CREATED | UPDATED | DELETED | FAILED
        public String             sfId;
        public String             errorCode;
        public String             errorMessage;
        public List<LineItemResult> lineItems;

        InvoiceResult(String invId, String stat, String sfId,
                      String errCode, String errMsg) {
            this.invoiceId    = invId;
            this.status       = stat;
            this.sfId         = sfId;
            this.errorCode    = errCode;
            this.errorMessage = errMsg;
            this.lineItems    = new List<LineItemResult>();
        }
    }

    global class LineItemResult {
        public String lineNo;
        public String status;
        public String sfId;
        public String errorCode;
        public String errorMessage;

        LineItemResult(String ln, String stat, String sfId,
                       String errCode, String errMsg) {
            this.lineNo       = ln;
            this.status       = stat;
            this.sfId         = sfId;
            this.errorCode    = errCode;
            this.errorMessage = errMsg;
        }
    }

    // ─── Error Codes ──────────────────────────────────────────────────────────
    // ERR-INV-001  Payload empty / unparseable
    // ERR-INV-002  Validation — required field missing on Inovice Level
    // ERR-INV-003  Order not found (404)
    // ERR-INV-004  Account not found for customerId
    // ERR-INV-005  Invoice already linked to a different Order
    // ERR-INV-006  invoiceTotal missing / unparseable
    // ERR-INV-007  invoiceId missing
    // ERR-LI-001   Line-item DML / processing error
    // ERR-LI-002   Line-item validation error (missing fields)
    // ERR-INV-500  Unexpected server error

    // ─── POST ─────────────────────────────────────────────────────────────────

    @HttpPost
    global static void doPost() {

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c>       auditLogs    = new List<Audit_Log__c>();
        List<InvoiceResult>      invResults   = new List<InvoiceResult>();

        try {
            // ── 1. Parse ──────────────────────────────────────────────────────
            String body = req.requestBody != null ? req.requestBody.toString() : '';
            if (String.isBlank(body)) {
                createPayload(req.requestBody != null ? req.requestBody.toString() : 'NULL', 'FAILED', 'Invoice', 'Request body is empty or unparseable');
                respond(res, 400, buildError('ERR-INV-001', 400,
                    'Request body is empty or unparseable'));
                return;
            }
			Payload_Object__c payloadObj = createPayload(req.requestBody != null ? req.requestBody.toString() : 'NULL', '', 'Invoice', '');
            List<OrderWrapper> orders = parseOrders(body);
             if (orders == null || orders.isEmpty()) {
                if (payloadObj != null) {
                    payloadObj.Status__c = 'FAILED';
                    payloadObj.JSONException_Message__c ='No orders found in payload';
                    update payloadObj;
                }
                respond(res, 400, buildError('ERR-INV-001', 400,
                    'No orders found in payload'));
                return;
            }
			
            // ── 2. Bulk-fetch supporting records ──────────────────────────────
            Set<String> orderIds    = collectOrderIds(orders);
            Set<String> customerIds = collectCustomerIds(orders);
            Set<String> invoiceIds  = collectInvoiceIds(orders);
            Set<String> lineItemIds = collectLineItemIds(orders);

            Map<String, Order__c>             orderMap       = fetchOrders(orderIds);
            Map<String, Invoice__c>           existingInvMap = fetchInvoices(invoiceIds);
            Map<String, Id>                   accountCIDMap  = fetchAccounts(customerIds);
            Map<String, Invoice_Line_Item__c> existingLineMap = fetchLineItems(lineItemIds);

            // ── 3. Process each order ─────────────────────────────────────────
            for (OrderWrapper ordWrap : orders) {
                // System.debug(
                //     'Processing Order => ' +
                //     JSON.serializePretty(ordWrap));

                if (String.isBlank(ordWrap.orderId)) {

                    String msg = 'Required field missing: orderId';

                    writeLog(
                        'Order',
                        null,
                        'UPSERT',
                        'ERROR',
                        'ERR-INV-002',
                        msg,
                        logsToInsert
                    );
                    if (payloadObj != null) {
                        payloadObj.Status__c = 'FAILED';
                        payloadObj.JSONException_Message__c = msg;
                        update payloadObj;
                    }

                    respond(
                        res,
                        400,
                        buildError('ERR-INV-002', 400, msg)
                    );

                    return;
                }

                Order__c ord = orderMap.get(ordWrap.orderId);

                if (ord == null) {
                    String msg = 'Order not found: ' + ordWrap.orderId;
                    writeLog('Order', ordWrap.orderId, 'UPSERT', 'ERROR',
                             'ERR-INV-003', msg, logsToInsert);
                    try {
                        if (payloadObj != null) {
                            payloadObj.Status__c = 'FAILED';
                            payloadObj.JSONException_Message__c = msg;
                            update payloadObj;
                        }
                    } catch (Exception ex) {
                        System.debug('Payload Update Error => ' + ex.getMessage());
                    }
                    respond(res, 404, buildError('ERR-INV-003', 404, msg));
                    return;
                }

                if (ordWrap.associatedInvoices == null
                        || ordWrap.associatedInvoices.isEmpty()) {
                    continue;
                }

                Id sfOrderId = ord.Id;

                for (AssociatedInvoice invPayload : ordWrap.associatedInvoices) {

                    String erpId = invPayload.invoiceId;

                    try {
                        // ── Validate invoice required fields (NEW LOGIC) ───────────────

                        // Resolve account first (needed for validation)
                        Id accountId = resolveAccount(
                            invPayload.customerId, accountCIDMap);

                        // Prepare required fields map
                        Map<String, Object> invoiceFieldMap = new Map<String, Object>{
                            'Invoice_Id__c'     => invPayload.invoiceId,
                            'Account_Number__c' => accountId,
                            'Invoice_Total__c'  => parseDecimal(invPayload.invoiceTotal),
                            'Site_ID__c'        => invPayload.invoiceSiteId,
                            'Invoicing_Date__c' => parseDate(invPayload.invoicingDate),
                            'CurrencyIsoCode'   => invPayload.currencyId, 
                            'Order__c'          => sfOrderId
                        };

                        // Find missing fields
                        List<String> missingFields = getMissingFields(invoiceFieldMap);

                        if (!missingFields.isEmpty()) {
                            String msg = 'Required field(s) missing: ' + String.join(missingFields, ', ');

                            invResults.add(new InvoiceResult(
                                erpId,
                                'FAILED',
                                null,
                                'ERR-INV-002',
                                msg
                            ));

                            writeLog('Invoice', erpId, 'UPSERT', 'ERROR',
                                    'ERR-INV-002', msg, logsToInsert);

                            continue;
                        }

                        // ── Handle soft-delete flag ───────────────────────────
                        if (invPayload.isDeleted == true) {
                            List<Invoice__c> invList = [
                                SELECT Id FROM Invoice__c
                                WHERE Invoice_Id__c = :erpId LIMIT 1
                            ];
                            if (!invList.isEmpty()) {
                                auditLogs.add(new Audit_Log__c(
                                    Record_Type__c = 'Invoice',
                                    External_Id__c = erpId,
                                    Message__c     = 'Hard Deleted'
                                ));
                                delete invList;
                            }
                            writeLog('Invoice', erpId, 'DELETE', 'SUCCESS',
                                     null, null, logsToInsert);
                            invResults.add(new InvoiceResult(
                                erpId, 'DELETED', null, null, null));
                            continue;
                        }

                        // ── Prevent order re-assignment ───────────────────────
                        Boolean isUpdate = existingInvMap.containsKey(erpId);
                        if (isUpdate) {
                            Invoice__c existing = existingInvMap.get(erpId);
                            if (existing.Order__c != sfOrderId) {
                                String msg =
                                    'Invoice ' + erpId
                                    + ' is already linked to a different Order.';
                                invResults.add(new InvoiceResult(
                                    erpId, 'FAILED', null, 'ERR-INV-005', msg));
                                writeLog('Invoice', erpId, 'UPSERT', 'ERROR',
                                         'ERR-INV-005', msg, logsToInsert);
                                continue;
                            }
                        }

                        List<LineItemResult> validationResults = new List<LineItemResult>();

                        Boolean hasValidationError =
                            hasLineValidationError(
                                invPayload.invoiceLineItems,
                                erpId,
                                ordWrap.orderId,
                                validationResults,
                                logsToInsert
                            );

                        if (hasValidationError) {

                            InvoiceResult failedWrap =
                                new InvoiceResult(
                                    erpId,
                                    'FAILED',
                                    null,
                                    'ERR-LI-002',
                                    'One or more line items failed validation'
                                );

                            failedWrap.lineItems = validationResults;

                            invResults.add(failedWrap);

                            writeLog(
                                'Invoice',
                                erpId,
                                'UPSERT',
                                'ERROR',
                                'ERR-LI-002',
                                'Line item validation failed',
                                logsToInsert
                            );

                            continue;
                        }

                        Invoice__c inv =
                            buildInvoice(
                                invPayload,
                                sfOrderId,
                                accountId
                            );

                        upsert inv Invoice__c.Invoice_Id__c;

                        System.debug(
                            'Invoice Upsert SUCCESS => ' +
                            inv.Id
                        );

                        List<LineItemResult> lineResults =
                            processLineItemsBulk(
                                invPayload.invoiceLineItems,
                                inv.Id,
                                sfOrderId,
                                erpId,
                                inv.CurrencyIsoCode,
                                existingLineMap,
                                logsToInsert
                            );

                        InvoiceResult wrap =
                            new InvoiceResult(
                                erpId,
                                isUpdate ? 'UPDATED' : 'CREATED',
                                inv.Id,
                                null,
                                null
                            );

                        wrap.lineItems = lineResults;

                        invResults.add(wrap);

                        writeLog(
                            'Invoice',
                            erpId,
                            'UPSERT',
                            'SUCCESS',
                            null,
                            null,
                            logsToInsert
                        );
                        
                    } catch (Exception ex) {

                        String msg = ex.getMessage();
                        System.debug('Invoice Processing FAILED');
                        System.debug('Invoice ERP Id => ' + erpId);
                        System.debug('Exception Message => ' + ex.getMessage());

                        // 🔹 Clean DML error (remove Salesforce ugly message)
                        if (msg.contains('REQUIRED_FIELD_MISSING')) {
                            msg = 'Required field(s) missing at database level';
                        }

                        invResults.add(new InvoiceResult(
                            erpId,
                            'FAILED',
                            null,
                            'ERR-INV-500',
                            msg
                        ));

                        writeLog(
                            'Invoice',
                            erpId,
                            'UPSERT',
                            'ERROR',
                            'ERR-INV-500',
                            msg,
                            logsToInsert
                        );
                    }
                }
            }

            // ── 4. Commit logs ────────────────────────────────────────────────
            if (!logsToInsert.isEmpty()) insert logsToInsert;
            if (!auditLogs.isEmpty())    insert auditLogs;

            Integer successCount = 0;
            Integer failedCount = 0;

            for (InvoiceResult r : invResults) {
                if (r.status == 'FAILED') {
                    failedCount++;
                } else {
                    successCount++;
                }
            }

            Integer total = invResults.size();

            String message = 'Invoice sync completed — '
                + successCount + ' succeeded, '
                + failedCount + ' failed, '
                + total + ' total';

            ApiResponse ok = new ApiResponse(true, message, 200);

            if (failedCount > 0 && successCount > 0) {
                ok.errorCode = 'PARTIAL_SUCCESS';
            }

            payloadObj.Status__c = failedCount > 0 ? 'FAILED' : 'SUCCESS';

            if (failedCount > 0) {

                List<String> errorMessages = new List<String>();

                for (InvoiceResult r : invResults) {
                    if (r.status == 'FAILED' && !String.isBlank(r.errorMessage)) {
                        errorMessages.add(
                            r.invoiceId + ' : ' + r.errorMessage
                        );
                    }
                }

                payloadObj.JSONException_Message__c = String.join(errorMessages, ' | ').left(32000);
            } else {
                payloadObj.JSONException_Message__c = null;
            }

            update payloadObj;

            ok.invoiceResults = invResults;
            respond(res, 200, ok);

        } catch (Exception e) {
            String msg = 'Unexpected error — '
                + e.getTypeName() + ': ' + e.getMessage();
            System.debug('Exception Message => '+ msg);
            try {
                Payload_Object__c payloadObj = [
                    SELECT Id
                    FROM Payload_Object__c
                    WHERE Object_Type__c = 'Invoice'
                    ORDER BY CreatedDate DESC
                    LIMIT 1
                ];

                payloadObj.Status__c = 'FAILED';
                payloadObj.JSONException_Message__c = msg.left(32000);

                update payloadObj;

            } catch (Exception ex) {
                System.debug(
                    'Payload Update Error => ' +
                    ex.getMessage()
                );
            }

            respond(res, 500, buildError('ERR-INV-500', 500, msg));
        }
    }

    // ─── DELETE ───────────────────────────────────────────────────────────────

    @HttpDelete
    global static void doDelete() {

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c>       auditLogs    = new List<Audit_Log__c>();
        List<InvoiceResult>      invResults   = new List<InvoiceResult>();

        try {
            String idsParam = req.params.get('ids');
            System.debug('DELETE Invoice Ids => ' + idsParam);
            if (String.isBlank(idsParam)) {
                respond(res, 400, buildError('ERR-INV-002', 400,
                    'Query parameter "ids" is required'));
                return;
            }

            Set<String> invoiceIds =
                new Set<String>(idsParam.split(','));

            Map<String, Invoice__c> invMap = new Map<String, Invoice__c>();
            for (Invoice__c inv : [
                SELECT Id, Invoice_Id__c FROM Invoice__c
                WHERE Invoice_Id__c IN :invoiceIds
            ]) {
                invMap.put(inv.Invoice_Id__c, inv);
            }

            List<Invoice__c> toDelete = new List<Invoice__c>();

            for (String invoiceId : invoiceIds) {
                if (!invMap.containsKey(invoiceId)) {
                    invResults.add(new InvoiceResult(
                        invoiceId, 'FAILED', null,
                        'ERR-INV-003', 'Invoice not found'));
                    writeLog('Invoice', invoiceId, 'DELETE', 'ERROR',
                             'ERR-INV-003', 'Invoice not found', logsToInsert);
                    continue;
                }

                toDelete.add(invMap.get(invoiceId));
                auditLogs.add(new Audit_Log__c(
                    Record_Type__c = 'Invoice',
                    External_Id__c = invoiceId,
                    Message__c     = 'Hard Deleted via API'
                ));
                invResults.add(new InvoiceResult(
                    invoiceId, 'DELETED', null, null, null));
                writeLog('Invoice', invoiceId, 'DELETE', 'SUCCESS',
                         null, null, logsToInsert);
            }

            if (!toDelete.isEmpty())     delete toDelete;
            if (!logsToInsert.isEmpty()) insert logsToInsert;
            if (!auditLogs.isEmpty())    insert auditLogs;

            Boolean allOk = true;
            for (InvoiceResult r : invResults) {
                if (r.status == 'FAILED') { allOk = false; break; }
            }

            ApiResponse resp = new ApiResponse(allOk,
                allOk ? 'All invoices deleted successfully'
                      : 'Some invoices could not be deleted', 200);
            resp.invoiceResults = invResults;
            respond(res, 200, resp);

        } catch (Exception e) {
            System.debug('Exception Message => '+ e.getMessage());
            respond(res, 500, buildError('ERR-INV-500', 500,
                'Unexpected error — ' + e.getTypeName() + ': ' + e.getMessage()));
        }
    }

    // ─── Line item processing ─────────────────────────────────────────────────

    private static List<LineItemResult> processLineItemsBulk(
        List<InvoiceLineItem>             lines,
        Id                                invoiceId,
        Id                                orderId,
        String                            invErpId,
        String                            currencyCode,
        Map<String, Invoice_Line_Item__c> existingMap,
        List<Integration_Log__c>          logs
    ) {
        List<LineItemResult>      results  = new List<LineItemResult>();
        List<Invoice_Line_Item__c> toUpsert = new List<Invoice_Line_Item__c>();

        if (lines == null || lines.isEmpty()) {
            return results;
        }

        for (InvoiceLineItem ln : lines) {
            // 🔹 Validate required fields (Line Item)
            Map<String, Object> lineFieldMap = new Map<String, Object>{
                //'Quantity__c'  => parseDecimal(ln.quantity),
                'Amount__c'    => parseDecimal(ln.amount),
                //'Reference__c' => ln.reference,
                'Ln_NO__c'     => ln.lnNo,
                'Invoice_Id__c'   => ln.invoiceId,
                'Order__c'      => String.isBlank(ln.orderId) ? String.valueOf(orderId) : ln.orderId
            };

            List<String> missingFields = getMissingFields(lineFieldMap);

            if (!missingFields.isEmpty()) {
                String msg = 'Required field(s) missing: ' + String.join(missingFields, ', ');

                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    'FAILED',
                    null,
                    'ERR-LI-002',
                    msg
                ));

                logs.add(createLog(
                    'Invoice Line',
                    (String.isBlank(ln.invoiceId) ? 'UNKNOWN' : ln.invoiceId) + '_' + ln.lnNo,
                    'FAILED',
                    msg
                ));

                continue;
            }

            // 🔹 Parent-child validation (CRITICAL)
            if (ln.invoiceId != invErpId) {
                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    'FAILED',
                    null,
                    'ERR-LI-004',
                    'Line invoiceId does not match parent invoiceId'
                ));

                logs.add(createLog(
                    'Invoice Line',
                    (String.isBlank(ln.invoiceId) ? 'UNKNOWN' : ln.invoiceId) + '_' + ln.lnNo,
                    'FAILED',
                    'InvoiceId mismatch with parent'
                ));

                continue;
            }
            String extId = ln.invoiceId + '_' + ln.lnNo;
            try {
                Boolean isUpdate = existingMap.containsKey(extId);

                toUpsert.add(new Invoice_Line_Item__c(
                    ERP_InvLine_ID__c        = extId,
                    Invoice__c               = invoiceId,
                    Order__c                 = orderId,
                    Ln_NO__c                 = String.valueOf(ln.lnNo),
                    Quantity__c              = parseDecimal(ln.quantity),
                    Reference__c             = ln.reference,
                    Packlist_ID__c           = ln.packlistId,
                    GL_Account_ID__c         = ln.glAccountId,
                    GL_Account_Description__c = ln.glAccountDescription,
                    Amount__c                = parseDecimal(ln.amount),
                    CurrencyIsoCode          = currencyCode
                ));

                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    isUpdate ? 'UPDATED' : 'CREATED',
                    null, null, null
                ));

                logs.add(createLog('Invoice Line', extId,
                    isUpdate ? 'UPDATED' : 'CREATED', 'SUCCESS'));

            } catch (Exception e) {
                System.debug('Exception Message => '+ e.getMessage());
                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    'FAILED', null, 'ERR-LI-001', e.getMessage()
                ));
                logs.add(createLog('Invoice Line', extId, 'FAILED', e.getMessage()));
            }
        }

        if (!toUpsert.isEmpty()) {
            //upsert toUpsert Invoice_Line_Item__c.ERP_InvLine_ID__c;

            try {
                upsert toUpsert Invoice_Line_Item__c.ERP_InvLine_ID__c;
            } catch (Exception ex) {
                System.debug('ILI UPSERT ERROR => ' + ex.getMessage());
                System.debug('STACK => ' + ex.getStackTraceString());
                throw ex;
            }

            // Back-fill Salesforce IDs into results
            Map<String, Id> lineNoToId = new Map<String, Id>();
            for (Invoice_Line_Item__c ili : toUpsert) {
                lineNoToId.put(ili.Ln_NO__c, ili.Id);
            }
            for (LineItemResult lr : results) {
                if (lineNoToId.containsKey(lr.lineNo)) {
                    lr.sfId = lineNoToId.get(lr.lineNo);
                }
            }
        }

        return results;
    }

    private static Boolean hasLineValidationError(
        List<InvoiceLineItem> lines,
        String invErpId,
        String parentOrderId,
        List<LineItemResult> results,
        List<Integration_Log__c> logs
    ) {

        if (lines == null || lines.isEmpty()) {
            return false;
        }

        Boolean hasError = false;

        for (InvoiceLineItem ln : lines) {

            Map<String, Object> lineFieldMap = new Map<String, Object>{
                //'Quantity__c'   => parseDecimal(ln.quantity),
                'Amount__c'     => parseDecimal(ln.amount),
                //'Reference__c'  => ln.reference,
                'Ln_NO__c'      => ln.lnNo,
                'Invoice_Id__c' => ln.invoiceId,
                'Order__c'      => String.isBlank(ln.orderId) ? parentOrderId : ln.orderId
            };

            List<String> missingFields =
                getMissingFields(lineFieldMap);

            if (!missingFields.isEmpty()) {

                String msg =
                    'Required field(s) missing: ' +
                    String.join(missingFields, ', ');

                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    'FAILED',
                    null,
                    'ERR-LI-002',
                    msg
                ));

                logs.add(createLog(
                    'Invoice Line',
                    (String.isBlank(ln.invoiceId)
                        ? 'UNKNOWN'
                        : ln.invoiceId) + '_' + ln.lnNo,
                    'FAILED',
                    msg
                ));

                hasError = true;
            }

            if (ln.invoiceId != invErpId) {

                results.add(new LineItemResult(
                    String.valueOf(ln.lnNo),
                    'FAILED',
                    null,
                    'ERR-LI-004',
                    'Line invoiceId does not match parent invoiceId'
                ));

                logs.add(createLog(
                    'Invoice Line',
                    (String.isBlank(ln.invoiceId)
                        ? 'UNKNOWN'
                        : ln.invoiceId) + '_' + ln.lnNo,
                    'FAILED',
                    'InvoiceId mismatch with parent'
                ));

                hasError = true;
            }
        }

        return hasError;
    }

    // ─── Helpers ──────────────────────────────────────────────────────────────

    @TestVisible
    private static List<OrderWrapper> parseOrders(String body) {
        Map<String, Object> jsonMap =
            (Map<String, Object>) JSON.deserializeUntyped(body);
        if (jsonMap.containsKey('orders')) {
            return (List<OrderWrapper>) JSON.deserialize(
                JSON.serialize(jsonMap.get('orders')),
                List<OrderWrapper>.class
            );
        }
        OrderWrapper single =
            (OrderWrapper) JSON.deserialize(body, OrderWrapper.class);
        return new List<OrderWrapper>{ single };
    }

    private static Set<String> collectOrderIds(List<OrderWrapper> orders) {
        Set<String> ids = new Set<String>();
        for (OrderWrapper o : orders) {
            if (o.orderId != null) ids.add(o.orderId);
        }
        return ids;
    }

    private static Set<String> collectCustomerIds(List<OrderWrapper> orders) {
        Set<String> ids = new Set<String>();
        for (OrderWrapper o : orders) {
            if (o.associatedInvoices == null) continue;
            for (AssociatedInvoice inv : o.associatedInvoices) {
                if (inv.customerId != null) ids.add(inv.customerId);
            }
        }
        return ids;
    }

    private static Set<String> collectInvoiceIds(List<OrderWrapper> orders) {
        Set<String> ids = new Set<String>();
        for (OrderWrapper o : orders) {
            if (o.associatedInvoices == null) continue;
            for (AssociatedInvoice inv : o.associatedInvoices) {
                if (inv.invoiceId != null) ids.add(inv.invoiceId);
            }
        }
        return ids;
    }

    private static Set<String> collectLineItemIds(List<OrderWrapper> orders) {

        Set<String> ids = new Set<String>();

        for (OrderWrapper o : orders) {

            if (o.associatedInvoices == null) continue;

            for (AssociatedInvoice inv : o.associatedInvoices) {

                if (inv.invoiceLineItems == null) continue;

                for (InvoiceLineItem li : inv.invoiceLineItems) {

                    if (li.invoiceId != null && li.lnNo != null) {

                        ids.add(li.invoiceId + '_' + li.lnNo);
                    }
                }
            }
        }

        return ids;
    }

    private static Map<String, Order__c> fetchOrders(Set<String> ids) {
        Map<String, Order__c> m = new Map<String, Order__c>();
        for (Order__c o : [
            SELECT Id, Account_CID__c, ERP_Order_ID__c,
                   Order_Amount__c, Billing_Account__c
            FROM Order__c
            WHERE ERP_Order_ID__c IN :ids
        ]) { m.put(o.ERP_Order_ID__c, o); }
        return m;
    }

    private static Map<String, Invoice__c> fetchInvoices(Set<String> ids) {
        Map<String, Invoice__c> m = new Map<String, Invoice__c>();
        for (Invoice__c inv : [
            SELECT Id, Invoice_Id__c, Order__c
            FROM Invoice__c
            WHERE Invoice_Id__c IN :ids
        ]) { m.put(inv.Invoice_Id__c, inv); }
        return m;
    }

    private static Map<String, Id> fetchAccounts(Set<String> cids) {
        Map<String, Id> m = new Map<String, Id>();
        for (Account acc : [
            SELECT Id, Customer_Number__c
            FROM Account
            WHERE Customer_Number__c IN :cids
        ]) { m.put(acc.Customer_Number__c, acc.Id); }
        return m;
    }

    private static Map<String, Invoice_Line_Item__c> fetchLineItems(
        Set<String> lineIds
    ) {

        Map<String, Invoice_Line_Item__c> m =
            new Map<String, Invoice_Line_Item__c>();

        if (lineIds == null || lineIds.isEmpty()) {
            return m;
        }

        for (Invoice_Line_Item__c li : [
            SELECT Id, ERP_InvLine_ID__c
            FROM Invoice_Line_Item__c
            WHERE ERP_InvLine_ID__c IN :lineIds
        ]) {

            m.put(li.ERP_InvLine_ID__c, li);
        }

        return m;
    }

    private static Id resolveAccount(
            String customerId, Map<String, Id> accountCIDMap) {
        if (String.isBlank(customerId)) return null;
        return accountCIDMap.get(customerId);
    }

    private static Integration_Log__c createLog(
            String type, String extId, String status, String msg) {
        return new Integration_Log__c(
            Object_Type__c = type,
            External_Id__c = extId,
            Status__c      = status,
            Message__c     = msg
        );
    }

    private static void writeLog(
        String type, String extId, String operation,
        String status, String errorCode, String errorMsg,
        List<Integration_Log__c> logs
    ) {
        logs.add(new Integration_Log__c(
            Object_Type__c  = type,
            External_Id__c  = extId,
            Operation__c    = operation,
            Status__c       = status,
            Error_Code__c   = errorCode,
            Error_Message__c = errorMsg != null ? errorMsg.left(1000) : null
        ));
    }

    private static Decimal parseDecimal(String val) {
        if (String.isBlank(val)) return null;
        return Decimal.valueOf(val);
    }

    private static Date parseDate(String s) {
        if (String.isBlank(s)) return null;
        return Datetime.valueOf(s).date();
    }

    private static Datetime parseDateTime(String s) {
        if (String.isBlank(s)) return null;
        return Datetime.valueOf(s);
    }

    private static Invoice__c buildInvoice(
            AssociatedInvoice p, Id orderId, Id accountId) {
        Decimal total = parseDecimal(p.invoiceTotal);
        Decimal paid  = parseDecimal(p.paidToDate);
        Decimal balanceDues = parseDecimal(p.balanceDue);
        return new Invoice__c(
            Invoice_Id__c       = p.invoiceId,
            Order__c            = orderId,
            Account_Number__c   = accountId,
            Site_ID__c          = p.invoiceSiteId,
            Invoice_Total__c    = total,
            Paid_to_Date__c     = paid,
            Balance_Due__c      = balanceDues,
            Invoicing_Date__c   = parseDate(p.invoicingDate),
            Posting_Date__c     = parseDate(p.postingDate),
            CurrencyIsoCode     = normalizeCurrency(p.currencyId),
            Terms__c            = p.terms,
            Receivables_Acct__c = p.receivablesAcct,
            Last_Updated_ERP__c = parseDateTime(p.lastModifiedDate)
        );
    }

    private static void respond(RestResponse res, Integer code, ApiResponse body) {
        res.statusCode   = code;
        body.httpStatus  = code;
        res.responseBody = Blob.valueOf(JSON.serialize(body));
    }

    private static ApiResponse buildError(
            String code, Integer status, String msg) {
        ApiResponse r = new ApiResponse(false, msg, status);
        r.errorCode = code;
        return r;
    }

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

    private static String normalizeCurrency(String erpCurrency) {

        if (String.isBlank(erpCurrency)) {
            return null;
        }

        Map<String, String> currencyMap = new Map<String, String>{
            'CDN' => 'CAD'
        };

        return currencyMap.containsKey(erpCurrency)
            ? currencyMap.get(erpCurrency)
            : erpCurrency;
    }

    // =============================================
    // HELPER — Create Payload_Object__c record
    // =============================================
    // private static void createPayload(String body, String status, String objectType, String jsonExec) {
    //     try {
    //         Payload_Object__c po    = new Payload_Object__c();
    //         po.JSON__c              = body;
    //         po.start_date__c        = Date.today();
    //         po.Status__c            = status;
    //         po.Object_Type__c       = objectType;
    //         po.JSONException_Message__c = jsonExec;
    //         insert po;
    //     } catch (Exception ex) {
    //         System.debug('ERR-PAY-001 — Payload_Object__c write failed: ' + ex.getMessage());
    //     }
    // }

    private static Payload_Object__c createPayload(String body,String status,String objectType,String jsonExec) {
        try {
            Payload_Object__c po = new Payload_Object__c();
            po.JSON__c = body;
            po.Start_Date__c = Date.today();
            po.Status__c = status;
            po.Object_Type__c = objectType;
            po.JSONException_Message__c = jsonExec;

            insert po;

            return po;

        } catch (Exception ex) {

            System.debug(
                'ERR-PAY-001 — Payload_Object__c write failed: '
                + ex.getMessage()
            );

            return null;
        }
    }

    // ─── DTOs ─────────────────────────────────────────────────────────────────

    global class OrderWrapper {
        public String orderId;
        public List<AssociatedInvoice> associatedInvoices;
    }

    global class AssociatedInvoice {
        public String  invoiceId;
        public String  invoiceSiteId;
        public String  customerId;
        public String  invoiceTotal;
        public String  paidToDate;
        public String balanceDue;
        public String  invoicingDate;
        public String  postingDate;
        public String  currencyId;
        public String  terms;
        public String  receivablesAcct;
        public Boolean isDeleted;
        public String lastModifiedDate;
        public List<InvoiceLineItem> invoiceLineItems;
    }

    global class InvoiceLineItem {
        public String  invoiceId;
        public String  lnNo;
        public String  quantity;
        public String  reference;
        public String  packlistId;
        public String  glAccountId;
        public String  glAccountDescription;
        public String  amount;
        public String orderId;
    }
}