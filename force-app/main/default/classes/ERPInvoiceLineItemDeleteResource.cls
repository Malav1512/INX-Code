@RestResource(urlMapping='/erp/invoicelineitem/*')
global with sharing class ERPInvoiceLineItemDeleteResource {

    // ─────────────────────────────────────────────────────────
    // Inner classes
    // ─────────────────────────────────────────────────────────

    global class ILIDeleteResult {
        public String id;
        public String status; // DELETED | NOT_FOUND | FAILED | PENDING
        public String errorCode;
        public String message;

        public ILIDeleteResult(String erpInvId) {
            this.id = erpInvId;
        }
    }

    global class ERPResponse {
        public Boolean success;
        public List<ILIDeleteResult> results;

        public ERPResponse(Boolean success, List<ILIDeleteResult> results) {
            this.success = success;
            this.results = results;
        }
    }

    // ─────────────────────────────────────────────────────────
    // DELETE handler
    // ─────────────────────────────────────────────────────────

    @HttpDelete
    global static ERPResponse doDelete() {

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;

        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c> auditLogs = new List<Audit_Log__c>();

        try {

            // 1. Resolve ids
            String rawIds = resolveIdsParam(req);

            if (String.isBlank(rawIds)) {
                res.statusCode = 400;
                return singleError(res, 'ERR-ILI-001',
                    'ids parameter or ERP Invoice Line ID in the URL path is required. ' +
                    'Expected: ?ids=INV001_10 or /erp/invoicelineitem/INV001_10');
            }

            // 2. Parse ids
            Set<String> uniqueIds = parseIds(rawIds);

            if (uniqueIds.isEmpty()) {
                res.statusCode = 400;
                return singleError(res, 'ERR-ILI-001',
                    'No valid (non-blank) ERP Invoice Line IDs were provided.');
            }

            // 3. Query Invoice Line Items
            Map<String, Invoice_Line_Item__c> iliByErpId = new Map<String, Invoice_Line_Item__c>();

            for (Invoice_Line_Item__c ili : [
                SELECT Id, ERP_InvLine_ID__c
                FROM Invoice_Line_Item__c
                WHERE ERP_InvLine_ID__c IN :uniqueIds
            ]) {
                iliByErpId.put(ili.ERP_InvLine_ID__c, ili);
            }

            // 4. Prepare lists
            List<Invoice_Line_Item__c> toDelete = new List<Invoice_Line_Item__c>();
            List<ILIDeleteResult> allResults = new List<ILIDeleteResult>();
            List<String> pendingIds = new List<String>();

            for (String erpId : uniqueIds) {
                ILIDeleteResult dr = new ILIDeleteResult(erpId);

                if (!iliByErpId.containsKey(erpId)) {
                    dr.status    = 'NOT_FOUND';
                    dr.errorCode = 'ERR-ILI-002';
                    dr.message   = 'No Invoice Line Item found for ERP_InvLine_ID__c: ' + erpId;

                    logsToInsert.add(buildLog(erpId, 'NOT_FOUND', dr.message));
                } else {
                    toDelete.add(iliByErpId.get(erpId));
                    pendingIds.add(erpId);
                    dr.status = 'PENDING';
                }

                allResults.add(dr);
            }

            // 5. Delete records
            if (!toDelete.isEmpty()) {
                List<Database.DeleteResult> dbResults = Database.delete(toDelete, false);

                Map<String, Boolean> successMap = new Map<String, Boolean>();
                Map<String, String> errorMap = new Map<String, String>();

                for (Integer i = 0; i < dbResults.size(); i++) {
                    Database.DeleteResult dbr = dbResults[i];
                    String erpId = pendingIds[i];

                    if (dbr.isSuccess()) {
                        successMap.put(erpId, true);

                        logsToInsert.add(buildLog(erpId, 'DELETED', 'SUCCESS'));

                        auditLogs.add(new Audit_Log__c(
                            Record_Type__c = 'Invoice_Line_Item__c',
                            External_Id__c = erpId,
                            Message__c     = 'Hard Deleted via API'
                        ));
                    } else {
                        List<String> msgs = new List<String>();
                        for (Database.Error e : dbr.getErrors()) {
                            msgs.add(e.getMessage());
                        }

                        String errMsg = String.join(msgs, '; ');

                        successMap.put(erpId, false);
                        errorMap.put(erpId, errMsg);

                        logsToInsert.add(buildLog(erpId, 'FAILED', errMsg));
                    }
                }

                // 6. Update results
                for (ILIDeleteResult dr : allResults) {
                    if (dr.status != 'PENDING') continue;

                    if (successMap.get(dr.id) == true) {
                        dr.status  = 'DELETED';
                        dr.message = null;
                    } else {
                        dr.status    = 'FAILED';
                        dr.errorCode = 'ERR-ILI-003';
                        dr.message   = errorMap.get(dr.id);
                    }
                }
            }

            // 7. Insert logs
            safeInsertLogs(logsToInsert);

            // 8. Insert audit logs
            if (!auditLogs.isEmpty()) {
                try {
                    insert auditLogs;
                } catch (Exception ex) {
                    System.debug('Audit log insert failed: ' + ex.getMessage());
                }
            }

            // 9. Final response
            Boolean overallSuccess = true;

            for (ILIDeleteResult dr : allResults) {
                if (dr.status == 'FAILED' || dr.status == 'NOT_FOUND') {
                    overallSuccess = false;
                    break;
                }
            }

            if (!overallSuccess && allResults.size() > 1) {
                res.statusCode = 207;
            }

            return new ERPResponse(overallSuccess, allResults);

        } catch (Exception e) {
            res.statusCode = 500;
            safeInsertLogs(logsToInsert);

            return singleError(res, 'ERR-ILI-005',
                'Unexpected error during Invoice Line Item delete — ' +
                e.getTypeName() + ': ' + e.getMessage());
        }
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private static String resolveIdsParam(RestRequest req) {
        String pathSegment = req.requestURI.substringAfterLast('/');

        if (String.isNotBlank(pathSegment)
            && !pathSegment.equalsIgnoreCase('invoicelineitem')
            && !pathSegment.equalsIgnoreCase('erp')) {
            return pathSegment;
        }

        return req.params.get('ids');
    }

    private static Set<String> parseIds(String raw) {
        Set<String> result = new Set<String>();

        for (String s : raw.split(',')) {
            String trimmed = s.trim();
            if (String.isNotBlank(trimmed)) {
                result.add(trimmed);
            }
        }
        return result;
    }

    private static ERPResponse singleError(RestResponse res, String errorCode, String message) {
        ILIDeleteResult dr = new ILIDeleteResult(null);
        dr.status    = 'FAILED';
        dr.errorCode = errorCode;
        dr.message   = message;

        return new ERPResponse(false, new List<ILIDeleteResult>{ dr });
    }

    private static Integration_Log__c buildLog(String erpId, String status, String message) {
        return new Integration_Log__c(
            Object_Type__c = 'Invoice_Line_Item__c',
            External_Id__c = erpId,
            Status__c      = status,
            Message__c     = message
        );
    }

    private static void safeInsertLogs(List<Integration_Log__c> logs) {
        if (logs == null || logs.isEmpty()) return;

        try {
            Database.insert(logs, false);
        } catch (Exception ex) {
            System.debug('Integration log insert failed: ' + ex.getMessage());
        }
    }
}