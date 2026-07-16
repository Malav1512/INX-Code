/**
 * @description REST Resource for deleting Order Line Items (Order Products) via ERP integration.
 *
 * Endpoint : DELETE /services/apexrest/erp/orderlineitem
 *
 * Supported ID formats
 *   • Single  : ?ids=SOAC002883_10
 *   • Multiple: ?ids=SOAC002883_10,SOAC002883_20,SOAC002884_10
 *   • URL path: /services/apexrest/erp/orderlineitem/SOAC002883_10
 *
 * Success Response (HTTP 200)
 * {
 *   "success": true,
 *   "results": [
 *     { "id": "SOAC002883_10", "status": "DELETED" }
 *   ]
 * }
 *
 * Partial-success Response (HTTP 207)
 * {
 *   "success": false,
 *   "results": [
 *     { "id": "SOAC002883_10", "status": "DELETED" },
 *     { "id": "SOAC002883_20", "status": "FAILED",    "errorCode": "ERR-OLI-003", "message": "..." },
 *     { "id": "SOAC002884_10", "status": "NOT_FOUND", "errorCode": "ERR-OLI-002", "message": "..." }
 *   ]
 * }
 *
 * Error Codes
 *   ERR-OLI-001  Missing / blank ids parameter
 *   ERR-OLI-002  No Order_Product__c found for the given ERP_OLI_ID__c
 *   ERR-OLI-003  Database delete failed (DML error returned per record)
 *   ERR-OLI-005  Unexpected server-side exception
 */
@RestResource(urlMapping='/erp/orderlineitem/*')
global with sharing class ERPOrderLineItemDeleteResource {

    // ─────────────────────────────────────────────────────────────────────────
    // Inner classes
    // ─────────────────────────────────────────────────────────────────────────

    global class OLIDeleteResult {
        public String id;           // ERP_OLI_ID__c value supplied by the caller
        public String status;       // DELETED | NOT_FOUND | FAILED | PENDING
        public String errorCode;
        public String message;

        public OLIDeleteResult(String erpOliId) {
            this.id = erpOliId;
        }
    }

    global class ERPResponse {
        public Boolean            success;
        public List<OLIDeleteResult> results;

        public ERPResponse(Boolean success, List<OLIDeleteResult> results) {
            this.success = success;
            this.results = results;
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // DELETE handler
    // ─────────────────────────────────────────────────────────────────────────

    @HttpDelete
    global static ERPResponse doDelete() {

        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;

        List<Integration_Log__c> logsToInsert = new List<Integration_Log__c>();
        List<Audit_Log__c>       auditLogs    = new List<Audit_Log__c>();

        try {

            // ── 1. Resolve the ids parameter ─────────────────────────────────
            //    Priority: URL path segment → query-string ?ids=
            String rawIds = resolveIdsParam(req);

            if (String.isBlank(rawIds)) {
                res.statusCode = 400;
                return singleError(res, 'ERR-OLI-001',
                    'ids parameter or ERP OLI ID in the URL path is required. ' +
                    'Expected: ?ids=SOAC002883_10  or  /erp/orderlineitem/SOAC002883_10');
            }

            // ── 2. Parse & deduplicate ────────────────────────────────────────
            Set<String> uniqueIds = parseIds(rawIds);

            if (uniqueIds.isEmpty()) {
                res.statusCode = 400;
                return singleError(res, 'ERR-OLI-001',
                    'No valid (non-blank) ERP OLI IDs were provided.');
            }

            // ── 3. Query Order_Product__c records ────────────────────────────────────
            Map<String, Order_Product__c> oliByErpId = new Map<String, Order_Product__c>();
            for (Order_Product__c oi : [
                SELECT Id, ERP_OLI_ID__c, Order__c
                FROM   Order_Product__c
                WHERE  ERP_OLI_ID__c IN :uniqueIds
            ]) {
                oliByErpId.put(oi.ERP_OLI_ID__c, oi);
            }

            // ── 4. Build work lists ───────────────────────────────────────────
            List<Order_Product__c>      toDelete    = new List<Order_Product__c>();
            List<OLIDeleteResult> allResults = new List<OLIDeleteResult>();
            // Preserve insertion order for result mapping after DML
            List<String>         pendingIds  = new List<String>();

            for (String erpId : uniqueIds) {
                OLIDeleteResult dr = new OLIDeleteResult(erpId);

                if (!oliByErpId.containsKey(erpId)) {
                    // ── ERR-OLI-002: Not found ────────────────────────────────
                    dr.status    = 'NOT_FOUND';
                    dr.errorCode = 'ERR-OLI-002';
                    dr.message   = 'No Order Line Item found for ERP_OLI_ID__c: ' + erpId;
                    logsToInsert.add(buildLog(erpId, 'NOT_FOUND', dr.message));
                } else {
                    toDelete.add(oliByErpId.get(erpId));
                    pendingIds.add(erpId);
                    dr.status = 'PENDING';
                }

                allResults.add(dr);
            }

            // ── 5. DML delete (partial success allowed) ───────────────────────
            if (!toDelete.isEmpty()) {
                List<Database.DeleteResult> dbResults = Database.delete(toDelete, false);

                // Build lookup maps from DML results
                Map<String, Boolean> successMap = new Map<String, Boolean>();
                Map<String, String>  errorMap   = new Map<String, String>();

                for (Integer i = 0; i < dbResults.size(); i++) {
                    Database.DeleteResult dbr  = dbResults[i];
                    String               erpId = pendingIds[i];

                    if (dbr.isSuccess()) {
                        successMap.put(erpId, true);
                        logsToInsert.add(buildLog(erpId, 'DELETED', 'SUCCESS'));

                        // ── Audit log: one entry per successfully deleted record ──
                        auditLogs.add(new Audit_Log__c(
                            Record_Type__c = 'Order_Product__c',
                            External_Id__c = erpId,
                            Message__c     = 'Hard Deleted via API'
                        ));
                    } else {
                        List<String> msgs = new List<String>();
                        for (Database.Error e : dbr.getErrors()) msgs.add(e.getMessage());
                        String errMsg = String.join(msgs, '; ');
                        successMap.put(erpId, false);
                        errorMap.put(erpId, errMsg);
                        logsToInsert.add(buildLog(erpId, 'FAILED', errMsg));
                    }
                }

                // ── 6. Resolve PENDING results ────────────────────────────────
                for (OLIDeleteResult dr : allResults) {
                    if (dr.status != 'PENDING') continue;

                    if (successMap.get(dr.id) == true) {
                        dr.status  = 'DELETED';
                        dr.message = null;
                    } else {
                        dr.status    = 'FAILED';
                        dr.errorCode = 'ERR-OLI-003';
                        dr.message   = errorMap.get(dr.id);
                    }
                }
            }

            // ── 7. Persist integration logs ───────────────────────────────────
            safeInsertLogs(logsToInsert);

            // ── 8. Persist audit logs ─────────────────────────────────────────
            if (!auditLogs.isEmpty()) {
                try {
                    insert auditLogs;
                } catch (Exception logEx) {
                    System.debug('ERR-LOG-001 — Audit_Log__c write failed: ' + logEx.getMessage());
                }
            }

            // ── 9. Build response ─────────────────────────────────────────────
            Boolean overallSuccess = true;
            for (OLIDeleteResult dr : allResults) {
                if (dr.status == 'FAILED' || dr.status == 'NOT_FOUND') {
                    overallSuccess = false;
                    break;
                }
            }

            // HTTP 207 Multi-Status when partially successful
            if (!overallSuccess && allResults.size() > 1) {
                res.statusCode = 207;
            }

            return new ERPResponse(overallSuccess, allResults);

        } catch (Exception e) {
            res.statusCode = 500;
            safeInsertLogs(logsToInsert);
            return singleError(res, 'ERR-OLI-005',
                'Unexpected error during Order Line Item delete — '
                + e.getTypeName() + ': ' + e.getMessage());
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Private helpers
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Resolves the ERP OLI ID(s) from:
     *   1. URL path  → /services/apexrest/erp/orderlineitem/SOAC002883_10
     *   2. Query param → ?ids=SOAC002883_10,SOAC002883_20
     */
    private static String resolveIdsParam(RestRequest req) {
        // Path segment after the last '/'
        String pathSegment = req.requestURI.substringAfterLast('/');

        // If the last segment is the resource name itself (no record id appended), ignore it
        if (String.isNotBlank(pathSegment)
                && !pathSegment.equalsIgnoreCase('orderlineitem')
                && !pathSegment.equalsIgnoreCase('erp')) {
            return pathSegment;
        }

        return req.params.get('ids');
    }

    /** Splits a comma-separated string and returns a deduplicated, trimmed set. */
    private static Set<String> parseIds(String raw) {
        Set<String> result = new Set<String>();
        for (String s : raw.split(',')) {
            String trimmed = s.trim();
            if (String.isNotBlank(trimmed)) result.add(trimmed);
        }
        return result;
    }

    /** Builds a single-result error ERPResponse and sets the HTTP status code. */
    private static ERPResponse singleError(RestResponse res, String errorCode, String message) {
        OLIDeleteResult dr = new OLIDeleteResult(null);
        dr.status    = 'FAILED';
        dr.errorCode = errorCode;
        dr.message   = message;
        return new ERPResponse(false, new List<OLIDeleteResult>{ dr });
    }

    /** Creates an Integration_Log__c record. */
    private static Integration_Log__c buildLog(String erpId, String status, String message) {
        return new Integration_Log__c(
            Object_Type__c = 'Order_Product__c',
            External_Id__c = erpId,
            Status__c      = status,
            Message__c     = message
        );
    }

    /** Inserts integration logs without throwing — log failures must never break the main flow. */
    private static void safeInsertLogs(List<Integration_Log__c> logs) {
        if (logs == null || logs.isEmpty()) return;
        try {
            Database.insert(logs, false);
        } catch (Exception ex) {
            System.debug('ERR-LOG-001 — Integration_Log__c write failed: ' + ex.getMessage());
        }
    }
}