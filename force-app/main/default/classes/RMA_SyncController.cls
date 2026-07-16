@RestResource(urlMapping='/rma/sync')
global class RMA_SyncController {

    // --- Request / Response Wrappers ---

    global class RMARequest {
        public RMAHeader rma;
        public List<RMALineItem> lineItems;
    }

    global class RMAHeader {
        public String siteId;
        public String rmaId;
        public String customerId;
        public String originalOrderId;
        public String newOrderId;
        public String newCustomerId;
        public String quoteId;
        public String type_x;           
        public String status;
        public String reason;
        public String lastUpdatedDate;
        public String underWarranty;
        public String shipFromOriginalOrder;
        public String returnToOriginalOrder;
        public String lastShippedDate;
        public String useQuotePricing;
        public String shipImmediate;
        public String firstName;
        public String mobile;
        public String email;
        public String serialNumbers;
    }

    global class RMALineItem {
        public String lnr;
        public String originalOrderLnr;
        public String newOrderLnr;
        public String orderedQuantity;
        public String coPieces;
        public String rtnQtyAuthorized;
        public String rtnPcsAuthorized;
        public String quantityReturned;
        public String quantityReshipped;
        public String piecesReceived;
        public String piecesShipped;
        public String workOrderBaseId;
        public String workOrderLotId;
        public String workOrderSplitId;
        public String workOrderSubId;
        public String partId;
        public String serviceChargeId;
    }

    // IMPORTANT: Changed to global to ensure visibility in the API response
    global class ApiResponse {
        public Boolean success;
        public String message;
        public String salesforceId;
        public String errorCode;
        public Integer httpStatus;
        public List<String> lineItemResults;

        public ApiResponse(Boolean s, String msg, Integer status) {
            this.success = s;
            this.message = msg;
            this.httpStatus = status;
        }
    }

    private static final String LOG_OBJ = 'RMASync';
    private static final Set<String> VALID_TYPES = new Set<String>{'C', 'F', 'R', 'E'};
    private static final Set<String> VALID_STATUSES = new Set<String>{'O', 'R', 'C', 'X', 'H'};
    
    private static final Map<String, String> TYPE_MAP = new Map<String, String>{
        'C' => 'Credit', 'F' => 'Repair', 'R' => 'Replace', 'E' => 'Evaluation' 
    };
    private static final Map<String, String> STATUS_MAP = new Map<String, String>{
        'O' => 'Open', 'R' => 'Received', 'C' => 'Closed', 'X' => 'Cancelled/Void', 'H' => 'Hold' 
    };

    public class RMASyncException extends Exception {}

    @HttpPost
    global static void syncRMA() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        
        // Ensure the response object exists
        if (res == null) {
            res = new RestResponse();
            RestContext.response = res;
        }

        res.addHeader('Content-Type', 'application/json');
        String rmaId = '';
        String rawBody = (req.requestBody != null) ? req.requestBody.toString() : '';
        ApiResponse apiResp;
        String body = rawBody.replace('"type":', '"type_x":');
        
        Savepoint sp = Database.setSavepoint();
        String targetObjectType = 'RMA_Device_Detail__c';
        
        try {
            RMARequest payload;
            try {
                payload = (RMARequest) JSON.deserialize(body, RMARequest.class);
            } catch (Exception parseEx) {
                apiResp = buildError('ERR-GEN-006', 400, 'JSON parsing error: ' + parseEx.getMessage());
                writeLog(null, null, 'UPSERT', 'Error', 'ERR-SYNC-001', parseEx.getMessage(), false);
                createPayload(body, 'Error', 'RMA_Device_Detail__c', parseEx.getMessage());
                respond(res, 400, apiResp);
                return;
            }

            if (payload == null || payload.rma == null) {
                apiResp = buildError('ERR-RMA-001', 400, 'Request validation failed — payload is empty');
                writeLog(null, rmaId, 'UPSERT', 'ERROR', 'ERR-RMA-006', apiResp.message, false);
                createPayload(body, 'Error', 'RMA_Device_Detail__c', apiResp.message);
                respond(res, 400, apiResp);
                return;
            }

            rmaId = payload.rma.rmaId;
            if (String.isBlank(rmaId)) {
                apiResp = buildError('ERR-RMA-001', 400, 'Request validation failed — RMA Id is empty');
                writeLog(null, rmaId, 'UPSERT', 'ERROR', 'ERR-RMA-006', apiResp.message, false);
                createPayload(body, 'Error', 'RMA_Device_Detail__c', apiResp.message);
                respond(res, 400, apiResp);
                return;
            }

            // 1. Check if there is an existing RMA_Device_Detail__c with RMA_ID__c = :rmaId
            List<RMA_Device_Detail__c> existingProd = [SELECT Id, Case__c FROM RMA_Device_Detail__c WHERE RMA_ID__c = :rmaId LIMIT 1];
            
            Id matchedCaseId = null;
            RMA_Device_Detail__c targetDeviceDetail = null;
            
            if (!existingProd.isEmpty()) {
                targetObjectType = 'RMA_Device_Detail__c';
                targetDeviceDetail = existingProd[0];
            } else {
                // Not found on Device Detail. Check Case level with strict exact match.
                List<Case> exactMatchCases = [
                    SELECT Id 
                    FROM Case 
                    WHERE custom_rma_number__c = :rmaId
                    LIMIT 2
                ];
                
                if (exactMatchCases.size() != 1) {
                    targetObjectType = 'RMA_Staging_Detail__c';
                } else {
                    matchedCaseId = exactMatchCases[0].Id;
                    List<RMA_Device_Detail__c> siblingRMAs = [
                        SELECT Id, Case__c 
                        FROM RMA_Device_Detail__c 
                        WHERE Case__c = :matchedCaseId
                        LIMIT 2
                    ];
                    
                    if (siblingRMAs.size() > 1) {
                        targetObjectType = 'RMA_Staging_Detail__c';
                    } else if (siblingRMAs.size() == 0) {
                        targetObjectType = 'RMA_Device_Detail__c';
                    } else {
                        targetObjectType = 'RMA_Device_Detail__c';
                        targetDeviceDetail = siblingRMAs[0];
                    }
                }
            }

            String inputType = payload.rma.type_x != null ? payload.rma.type_x.toUpperCase().trim() : '';
            String inputStatus = payload.rma.status != null ? payload.rma.status.toUpperCase().trim() : '';

            if (!VALID_TYPES.contains(inputType)) {
                apiResp = buildError('ERR-RMA-006', 400, 'Invalid Type: ' + inputType);
                writeLog(null, rmaId, 'UPSERT', 'ERROR', 'ERR-RMA-006', apiResp.message, false);
                createPayload(body, 'Error', targetObjectType, apiResp.message);
                respond(res, 400, apiResp);
                return; 
            }

            if (!VALID_STATUSES.contains(inputStatus)) {
                apiResp = buildError('ERR-RMA-007', 400, 'Invalid Status: ' + inputStatus);
                writeLog(null, rmaId, 'UPSERT', 'ERROR', 'ERR-RMA-007', apiResp.message, false);
                createPayload(body, 'Error', targetObjectType, apiResp.message);
                respond(res, 400, apiResp);
                return; 
            }

            Id recordId;
            List<String> lineResults = new List<String>();

            if (targetObjectType == 'RMA_Device_Detail__c') {
                RMA_Device_Detail__c rmaRecord = buildRMARecord(payload.rma);
            
                if (targetDeviceDetail != null) {
                    rmaRecord.Id = targetDeviceDetail.Id;
                    if (targetDeviceDetail.Case__c != null) {
                        // Preserve existing Case link
                    } else if (matchedCaseId != null) {
                        rmaRecord.Case__c = matchedCaseId;
                    }
                } else if (matchedCaseId != null) {
                    rmaRecord.Case__c = matchedCaseId;
                }
            
                upsert rmaRecord;
                recordId = rmaRecord.Id;
                
                if (payload.lineItems != null) {
                    targetObjectType = 'RMA_Line_Item__c';
                    lineResults = buildLineItems(recordId, payload.lineItems);
                }
                
                createPayload(body, 'Success', 'RMA_Device_Detail__c', '');
                writeLog(recordId, rmaId, 'UPSERT', 'Success', null, 'Sync Successful', false);
                apiResp = new ApiResponse(true, 'RMA Device Detail synced successfully', 200);
                
            } else {
                List<RMA_Staging_Detail__c> existingStaging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = :rmaId LIMIT 1];
                RMA_Staging_Detail__c stagingRecord = buildStagingRecord(payload.rma);
                if (!existingStaging.isEmpty()) stagingRecord.Id = existingStaging[0].Id;
               
                upsert stagingRecord;
                recordId = stagingRecord.Id;
                
                if (payload.lineItems != null) {
                    targetObjectType = 'RMA_Line_Item__c';
                    lineResults = buildLineItems(recordId, payload.lineItems);
                }
                
                createPayload(body, 'Success', 'RMA_Staging_Detail__c', '');
                apiResp = new ApiResponse(true, 'RMA Staging Detail synced successfully', 200);
                writeLog(recordId, rmaId, 'UPSERT', 'Success', null, 'Saved to Staging', false);
            }
            apiResp.salesforceId = recordId;
            apiResp.lineItemResults = lineResults.isEmpty() ? null : lineResults;
            respond(res, 200, apiResp);

        } catch (Exception e) {
            Database.rollback(sp);
            apiResp = buildError('ERR-GEN-006', 500, 'System Error: ' + e.getMessage());
            writeLog(null, rmaId, 'UPSERT', 'Error', 'ERR-SYNC-001', e.getMessage(), false);
            createPayload(body, 'Error', targetObjectType, e.getMessage());
            respond(res, 500, apiResp);
        }
    }

    private static List<String> buildLineItems(Id parentId, List<RMALineItem> items) {
        List<String> results = new List<String>();
        List<RMA_Line_Item__c> recordsToInsert = new List<RMA_Line_Item__c>();
        String sObjName = parentId.getSObjectType().getDescribe().getName();
        String parentField = (sObjName == 'RMA_Staging_Detail__c') ? 'RMA_Staging_Detail__c' : 'RMA_Device_Detail__c';

        // 1. Query and delete all existing line items linked to this parent
        String deleteQuery = 'SELECT Id FROM RMA_Line_Item__c WHERE ' + parentField + ' = :parentId';
        List<RMA_Line_Item__c> existingLines = Database.query(deleteQuery);
        if (!existingLines.isEmpty()) {
            delete existingLines;
        }

        // 2. Build and insert new line items from the payload
        for (RMALineItem li : items) {
            Decimal dLnr = toDecimal(li.lnr);
            if (dLnr == null) {
                throw new RMASyncException('Line item number (lnr) is required and must be a valid number. Value: ' + li.lnr);
            }
            Integer currentLnr = dLnr.intValue();

            RMA_Line_Item__c line = new RMA_Line_Item__c();
            if (sObjName == 'RMA_Staging_Detail__c') {
                line.RMA_Staging_Detail__c = parentId;
            } else {
                line.RMA_Device_Detail__c = parentId;
            }

            line.Line_Number__c = currentLnr;
            line.Original_Order_Line__c = li.originalOrderLnr;
            line.New_Order_Line_Number__c = toDecimal(li.newOrderLnr);
            line.Part_ID__c = li.partId;
            line.Service_Charge_ID__c = li.serviceChargeId;
            line.Order_Quantity__c = toDecimal(li.orderedQuantity);
            line.C_O_Pieces__c = toDecimal(li.coPieces);
            line.Return_Qty_Authorized__c = toDecimal(li.rtnQtyAuthorized);
            line.Return_Pieces_Authorized__c = toDecimal(li.rtnPcsAuthorized);
            line.Quantity_Returned__c = toDecimal(li.quantityReturned);
            line.Quantity_Re_shipped__c = toDecimal(li.quantityReshipped);
            line.Pieces_Received__c = toDecimal(li.piecesReceived);
            line.Pieces_Shipped__c = toDecimal(li.piecesShipped);
            line.Job_ID__c = li.workOrderBaseId;
            line.Lot_ID__c = li.workOrderLotId;
            line.Split_ID__c = li.workOrderSplitId;

            recordsToInsert.add(line);
        }

        if (!recordsToInsert.isEmpty()) {
            insert recordsToInsert;
        }
        return results;
    }

    private static void respond(RestResponse res, Integer code, ApiResponse body) {
        res.statusCode = code;
        res.responseBody = Blob.valueOf(JSON.serialize(body));
    }

    private static ApiResponse buildError(String code, Integer status, String msg) {
        ApiResponse r = new ApiResponse(false, msg, status);
        r.errorCode = code;
        return r;
    }

    private static Decimal calculateDeviceCount(String serials) {
        if (String.isBlank(serials) || serials.trim().equalsIgnoreCase('null')) {
            return null;
        }
        List<String> parts = serials.split(',');
        Integer count = 0;
        for (String part : parts) {
            String trimmed = part.trim();
            if (String.isNotBlank(trimmed) && !trimmed.equalsIgnoreCase('null')) {
                count++;
            }
        }
        return count == 0 ? null : count;
    }

    private static RMA_Device_Detail__c buildRMARecord(RMAHeader h) {
        RMA_Device_Detail__c r = new RMA_Device_Detail__c();
        r.RMA_ID__c = h.rmaId;
        r.Site_ID__c = h.siteId;
        r.Customer_ID__c = h.customerId;
        r.Original_SO_Number__c = h.originalOrderId;
        r.New_Order__c = h.newOrderId;
        r.New_Customer_ID__c = h.newCustomerId;
        r.Type__c = mapType(h.type_x);
        r.Status__c = mapStatus(h.status);
        r.Device_Serial_Number__c = h.serialNumbers;
        r.Contact_Name__c = h.firstName;
        r.Contact_Mobile__c = h.mobile;
        r.Contact_Email__c = ERPAccountServiceAPI.extractEmail(h.email);
        r.Under_Warranty__c = toBoolean(h.underWarranty);
        r.Ship_From_Original_Order__c = toBoolean(h.shipFromOriginalOrder);
        r.Return_To_Original_Order__c = toBoolean(h.returnToOriginalOrder);
        r.Ship_Before_Return_Receipt__c = toBoolean(h.shipImmediate);
        r.Use_Quote_Pricing__c = toBoolean(h.useQuotePricing);
        r.of_Devices__c = calculateDeviceCount(h.serialNumbers);
        r.Source__c = 'ERP';
        r.Reason__c  = h.reason;
        r.Salesforce_Origin_Flag__c = false;
        return r;
    }

    private static RMA_Staging_Detail__c buildStagingRecord(RMAHeader h) {
        RMA_Staging_Detail__c s = new RMA_Staging_Detail__c();
        s.RMA_ID__c = h.rmaId;
        s.Site_ID__c = h.siteId;
        s.Customer_ID__c = h.customerId;
        s.Original_SO_Number__c = h.originalOrderId;
        s.New_Order__c = h.newOrderId;
        s.New_Customer_ID__c = h.newCustomerId;
        s.Type__c = mapType(h.type_x);
        s.Status__c = mapStatus(h.status);
        s.Device_Serial_Number__c = h.serialNumbers;
        s.Contact_Name__c = h.firstName;
        s.Contact_Mobile__c = h.mobile;
        s.Contact_Email__c = ERPAccountServiceAPI.extractEmail(h.email);
        s.Under_Warranty__c = toBoolean(h.underWarranty);
        s.Ship_From_Original_Order__c = toBoolean(h.shipFromOriginalOrder);
        s.Return_To_Original_Order__c = toBoolean(h.returnToOriginalOrder);
        s.Ship_Before_Return_Receipt__c = toBoolean(h.shipImmediate);
        s.Use_Quote_Pricing__c = toBoolean(h.useQuotePricing);
        s.of_Devices__c = calculateDeviceCount(h.serialNumbers);
        s.Source__c = 'ERP';
        s.Reason__c  = h.reason;
        s.Salesforce_Origin_Flag__c = false;
        return s;
    }

    private static String mapType(String code) {
        if (String.isBlank(code)) return null;
        return TYPE_MAP.containsKey(code) ? TYPE_MAP.get(code) : code;
    }
    
    private static String mapStatus(String code) {
        if (String.isBlank(code)) return null;
        return STATUS_MAP.containsKey(code) ? STATUS_MAP.get(code) : code;
    }

    private static Boolean toBoolean(String val) {
        return (val != null && val.equalsIgnoreCase('Y'));
    }

    private static Decimal toDecimal(String val) {
        if (String.isBlank(val)) return null;
        try { return Decimal.valueOf(val); } catch (Exception e) { return null; }
    }

    private static void writeLog(Id sfId, String erpId, String operation, String status, String errorCode, String errorMessage, Boolean retryEligible) {
        try {
            Integration_Log__c log = new Integration_Log__c();
            log.Object_Type__c = LOG_OBJ;
            log.ERP_Record_Id__c = erpId;
            log.Salesforce_Record_Id__c = sfId != null ? String.valueOf(sfId) : null;
            log.Operation__c = operation;
            log.Status__c = status;
            log.Error_Code__c = errorCode;
            log.Error_Message__c = errorMessage != null ? errorMessage.left(1000) : null;
            insert log;
            system.debug('log.Id --> '+log.Id);
        } catch (Exception logEx) {
            System.debug('Log fail: ' + logEx.getMessage());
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
}