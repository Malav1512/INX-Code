/**
 * RMAIntegrationService
 * ─────────────────────────────────────────────────────────────────────────────
 * Handles all ERP callouts for RMA creation.
 *
 * Flow:
 *   1. Authenticate  → POST /login  → JWT token
 *   2. Create RMA    → POST /create_rma  → rmaId
 *   3. Insert        → RMA_Device_Detail__c  (ONLY on ERP success)
 *
 * Design decisions (from TDD):
 *   - No Named Credential; direct HTTP callouts with manual token handling.
 *   - ERP is system of record: record is never inserted if ERP fails.
 *   - Full ERP JSON response stored in ERP_Response__c.
 * ─────────────────────────────────────────────────────────────────────────────
 */
public with sharing class RMAIntegrationService {

    // ── Configuration ────────────────────────────────────────────────────────
    // Store credentials in Custom Metadata / Custom Settings in production.
    private static final String ERP_BASE_URL  = RMAConfig__mdt.getInstance('Default').ERP_Base_URL__c;
    private static final String ERP_USERNAME  = RMAConfig__mdt.getInstance('Default').ERP_Username__c;
    private static final String ERP_PASSWORD  = RMAConfig__mdt.getInstance('Default').ERP_Password__c;
    private static final Integer CALLOUT_TIMEOUT = 30000; // 30 s

    // ── Public Entry Point ───────────────────────────────────────────────────



    /**
     * Called by the LWC record page approval handler.
     * Authenticates and creates RMA in ERP for an existing record, then updates the Case's RMA Number.
     *
     * @param rmaRecordId  The Id of the RMA record already marked as Approved in Salesforce.
     * @return             RMAResult with success flag, rmaId, or error message.
     */
    @AuraEnabled
    public static RMAResult approveRMA(
        Id rmaRecordId,
        String rmaCategory,
        String rmaDevicesSentTo,
        String rmaByBusinessCategory,
        String rmaInitiateDateStr
    ) {
        return approveRMAWithReason(rmaRecordId, rmaCategory, rmaDevicesSentTo, rmaByBusinessCategory, rmaInitiateDateStr, null);
    }

    @AuraEnabled
    public static RMAResult approveRMAWithReason(
        Id rmaRecordId,
        String rmaCategory,
        String rmaDevicesSentTo,
        String rmaByBusinessCategory,
        String rmaInitiateDateStr,
        String rmaReason
    ) {
        try {
            // 1. Query the existing RMA record to build the request payload
            RMA_Device_Detail__c rma = [
                SELECT  Id,
                        Case__c,
                        Device_Serial_Number__c,
                        Reason__c,
                        Original_SO_Number__c,
                        Site_ID__c,
                        Under_Warranty__c,
                        ERP_ContactId__c,
                        FirstName__c,
                        LastName__c,
                        Initial__c,
                        Position__c,
                        Honorific__c,
                        Salutation__c,
                        Phone__c,
                        Fax__c,
                        Contact_Mobile__c,
                        Contact_Email__c,
                        PhoneExt__c,
                        of_Devices__c,
                        Salesforce_Origin_Flag__c,
                        RMA_ID__c
                FROM    RMA_Device_Detail__c
                WHERE   Id = :rmaRecordId
                LIMIT   1
            ];

            // If the RMA was not initiated from Salesforce (i.e. originated in ERP),
            // directly approve it locally without making the outbound ERP callout.
            if (rma.Salesforce_Origin_Flag__c == false) {
                rma.Approval_Status__c = 'Approve';
                try {
                    RMAContext.bypassCaseRMASync = true;
                    update rma;
                } finally {
                    RMAContext.bypassCaseRMASync = false;
                }
                return RMAResult.success(rma.RMA_ID__c, rma.Id);
            }

            // 2. Map fields to RMARequest DTO
            RMARequest request = new RMARequest();
            request.serialNumber = rma.Device_Serial_Number__c;
            request.reason = String.isNotBlank(rmaReason) ? rmaReason : rma.Reason__c;
            request.originalOrder = rma.Original_SO_Number__c;
            request.siteId = rma.Site_ID__c;
            request.underWarranty = rma.Under_Warranty__c;
            request.erpContactId = rma.ERP_ContactId__c;
            request.firstName = rma.FirstName__c;
            request.lastName = rma.LastName__c;
            request.initial = rma.Initial__c;
            request.position = rma.Position__c;
            request.honorific = rma.Honorific__c;
            request.salutation = rma.Salutation__c;
            request.phone = rma.Phone__c;
            request.fax = rma.Fax__c;
            request.contactMobile = rma.Contact_Mobile__c;
            request.contactEmail = rma.Contact_Email__c;
            request.phoneExt = rma.PhoneExt__c;
            request.caseId = rma.Case__c;
            request.totalDevicesRma = rma.of_Devices__c;

            // Step 1 – Authenticate
            String token = authenticate();

            // Step 2 – Create RMA in ERP
            ERPResponse erpResponse = callCreateRMA(token, request);

            // Step 3 – Validate ERP response
            if (!erpResponse.success) {
                return RMAResult.failure(
                    String.isNotBlank(erpResponse.errorMessage)
                        ? erpResponse.errorMessage
                        : 'ERP RMA creation failed.'
                );
            }

            // Step 4 - Map and update existing RMA record with response details
            mapERPResponseToRecord(rma, erpResponse);
            rma.Approval_Status__c = 'Approve';
            if (String.isNotBlank(rmaReason)) {
                rma.Reason__c = rmaReason;
            }
            
            try {
                // Prevent duplicate sync calls during direct update
                RMAContext.bypassCaseRMASync = true;
                update rma;
            } finally {
                RMAContext.bypassCaseRMASync = false;
            }

            // Step 5 - Update Case record's custom_rma_number__c and validation fields
            if (rma.Case__c != null) {
                List<Case> cases = [
                    SELECT custom_rma_number__c
                    FROM Case
                    WHERE Id = :rma.Case__c
                    LIMIT 1
                ];
                if (!cases.isEmpty()) {
                    String existingRMAs = cases[0].custom_rma_number__c;
                    String updatedRMANumbers = erpResponse.rmaId;
                    if (String.isNotBlank(existingRMAs)) {
                        List<String> rmaList = existingRMAs.split(',');
                        if (!rmaList.contains(erpResponse.rmaId)) {
                            rmaList.add(erpResponse.rmaId);
                        }
                        updatedRMANumbers = String.join(rmaList, ',');
                    }

                    Datetime rmaInitiateDate = null;
                    if (String.isNotBlank(rmaInitiateDateStr)) {
                        rmaInitiateDate = (Datetime)JSON.deserialize('"' + rmaInitiateDateStr + '"', Datetime.class);
                    }

                    update new Case(
                        Id = rma.Case__c,
                        custom_rma_number__c = updatedRMANumbers,
                        custom_rma_category__c = rmaCategory,
                        custom_rma_devices_sent_to__c = rmaDevicesSentTo,
                        rma_by_business_category__c = rmaByBusinessCategory,
                        custom_rma_initiate_date__c = rmaInitiateDate
                    );
                }
            }

            return RMAResult.success(erpResponse.rmaId, rma.Id);

        } catch (Exception ex) {
            return RMAResult.failure('Approval callout failed: ' + ex.getMessage());
        }
    }

    // ── Authentication ───────────────────────────────────────────────────────

    @TestVisible
    private static String authenticate() {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(ERP_BASE_URL + '/login');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(CALLOUT_TIMEOUT);

        Map<String, String> body = new Map<String, String>{
            'username' => ERP_USERNAME,
            'password' => ERP_PASSWORD
        };
        req.setBody(JSON.serialize(body));
        System.debug('LOGIN REQUEST BODY => ' + req.getBody());

        HttpResponse res = new Http().send(req);
        System.debug('LOGIN RESPONSE STATUS => ' + res.getStatusCode());
        System.debug('LOGIN RESPONSE BODY => ' + res.getBody());

        if (res.getStatusCode() != 200) {
            throw new RMAException(
                'ERP login failed. HTTP ' + res.getStatusCode() + ': ' + res.getBody()
            );
        }

        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        String token = (String) parsed.get('token');

        if (String.isBlank(token)) {
            throw new RMAException('ERP login response did not contain a token.');
        }

        return token;
    }

    // ── Create RMA Callout ───────────────────────────────────────────────────

    @TestVisible
    private static ERPResponse callCreateRMA(String token, RMARequest request) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(ERP_BASE_URL + '/create_rma');
        req.setMethod('PUT');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Authorization', 'Bearer ' + token);
        req.setTimeout(CALLOUT_TIMEOUT);
        req.setBody(buildERPPayload(request));

        System.debug('CREATE RMA REQUEST ENDPOINT => ' + req.getEndpoint());
        System.debug('CREATE RMA REQUEST METHOD => ' + req.getMethod());
        System.debug('CREATE RMA REQUEST BODY => ' + req.getBody());
        System.debug('CREATE RMA AUTH HEADER => ' + req.getHeader('Authorization'));

        HttpResponse res = new Http().send(req);
        System.debug('RESPONSE BODY => ' + res.getBody());

        ERPResponse erpRes = new ERPResponse();
        erpRes.statusCode  = res.getStatusCode();
        erpRes.rawBody     = res.getBody();
        

        if (res.getStatusCode() != 200) {
            erpRes.success = false;
            String detailedError = null;
            String responseBody = res.getBody();
            if (String.isNotBlank(responseBody)) {
                try {
                    Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                    detailedError = (String) parsed.get('message');
                    if (String.isBlank(detailedError)) {
                        detailedError = (String) parsed.get('error');
                    }
                } catch (Exception e) {
                    detailedError = 'ERP returned HTTP ' + res.getStatusCode() + ' (JSON parsing failed: ' + e.getMessage() + ')';
                }
            } else {
                detailedError = 'ERP returned HTTP ' + res.getStatusCode() + ' with an empty response.';
            }
            
            if (String.isNotBlank(detailedError)) {
                erpRes.errorMessage = detailedError;
            } else {
                erpRes.errorMessage = 'ERP returned HTTP ' + res.getStatusCode();
            }
            return erpRes;
        }

        // Parse success / error shape
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        erpRes.success = parsed.get('success') == true;

        if (erpRes.success) {
            // Drill down: rma_details → rma → rmaId
            Map<String, Object> rmaDetails = (Map<String, Object>) parsed.get('rma_details');
            if (rmaDetails != null) {
                Map<String, Object> rma = (Map<String, Object>) rmaDetails.get('rma');
                if (rma != null) {
                    erpRes.rmaId = (String) rma.get('rmaId');
                }
            }
            if (String.isBlank(erpRes.rmaId)) {
                erpRes.success = false;
                erpRes.errorMessage = 'ERP returned success but rmaId is missing.';
            }
        } else {
            erpRes.errorMessage = (String) parsed.get('message');
            if (String.isBlank(erpRes.errorMessage)) {
                erpRes.errorMessage = (String) parsed.get('error');
            }
        }

        return erpRes;
    }

    // ── Build ERP JSON Payload ───────────────────────────────────────────────

    @TestVisible
    private static String buildERPPayload(RMARequest request) {

        Map<String, Object> payload = new Map<String, Object>();

        // ─────────────────────────────
        // CORE FIELDS (FROM LWC)
        // ─────────────────────────────
        payload.put('ORG_CUST_ORDER_ID', request.originalOrder);
        payload.put('IS_WARRANTY', request.underWarranty ? 'Y' : 'N');
        payload.put('RETURN_REASON_CODE', request.reason);
        payload.put('SITE_ID', request.siteId);
        payload.put('SERIAL_NUMBERS', request.serialNumber);

        // ─────────────────────────────
        // CONTACT FIELDS (FROM LWC ONLY)
        // ─────────────────────────────
        payload.put('CONTACT_ID', String.isNotBlank(request.erpContactId) ? request.erpContactId : '');
        payload.put('CONTACT_FIRST_NAME', request.firstName);
        payload.put('CONTACT_LAST_NAME', request.lastName);
        payload.put('CONTACT_INITIAL', request.initial);
        payload.put('CONTACT_POSITION', request.position);
        payload.put('CONTACT_HONORIFIC', request.honorific);
        payload.put('CONTACT_SALUTATION', request.salutation);
        payload.put('CONTACT_PHONE', request.phone);
        payload.put('CONTACT_FAX', request.fax);
        payload.put('CONTACT_MOBILE', request.contactMobile);
        payload.put('CONTACT_EMAIL', request.contactEmail );
        payload.put('CONTACT_PHONE_EXT', request.phoneExt);

        // ─────────────────────────────
        // OPTIONAL
        // ─────────────────────────────
        payload.put('USER_1', null);

        String jsonPayload = JSON.serialize(payload);
        System.debug('FINAL ERP PAYLOAD => ' + jsonPayload);

        return jsonPayload;
    }

    // ── Map ERP Response to Existing Record ──────────────────────────────────

    private static void mapERPResponseToRecord(RMA_Device_Detail__c rec, ERPResponse erpRes) {
        Map<String, Object> parsed =
            (Map<String, Object>) JSON.deserializeUntyped(erpRes.rawBody);

        Map<String, Object> rmaDetails =
            (Map<String, Object>) parsed.get('rma_details');

        Map<String, Object> rma =
            (Map<String, Object>) rmaDetails.get('rma');

        if (rma == null || String.isBlank((String) rma.get('rmaId'))) {
            throw new RMAException('Invalid ERP response: RMID missing');
        }

        // ─────────────────────────────
        // CORE
        // ─────────────────────────────
        rec.RMA_ID__c              = (String) rma.get('rmaId');
        rec.Customer_ID__c         = (String) rma.get('customerId');
        rec.New_Customer_ID__c     = (String) rma.get('newCustomerId');
        rec.Original_SO_Number__c  = (String) rma.get('originalOrderId');
        rec.New_Order__c           = (String) rma.get('newOrderId');
        rec.Site_ID__c             = (String) rma.get('siteId');

        // ─────────────────────────────
        // CONTACT
        // ─────────────────────────────
        rec.ERP_ContactId__c   = (String) rma.get('contactId');
        rec.FirstName__c       = (String) rma.get('firstName');
        rec.LastName__c        = (String) rma.get('lastName');
        rec.Initial__c         = (String) rma.get('initial');
        rec.Honorific__c       = (String) rma.get('honorific');
        rec.Position__c        = (String) rma.get('position');
        rec.Salutation__c      = (String) rma.get('salutation');

        rec.Contact_Email__c   = (String) rma.get('email');
        rec.Contact_Mobile__c  = (String) rma.get('mobile');
        rec.Phone__c           = (String) rma.get('phone');
        rec.Fax__c             = (String) rma.get('fax');
        rec.PhoneExt__c        = (String) rma.get('phoneExt');

        // ─────────────────────────────
        // DEVICE
        // ─────────────────────────────
        rec.Device_Serial_Number__c = (String) rma.get('serialNumbers');

        // ─────────────────────────────
        // ORDER / CUSTOMER
        // ─────────────────────────────
        rec.Quote_Id__c = (String) rma.get('quoteId');

        // ─────────────────────────────
        // STATUS / TYPE / REASON
        // ─────────────────────────────
        rec.Status__c = mapStatus((String) rma.get('status'));
        rec.Type__c   = mapType((String) rma.get('type'));
        rec.Reason__c = (String) rma.get('reason');

        // ─────────────────────────────
        // BOOLEAN FLAGS
        // ─────────────────────────────
        rec.Under_Warranty__c = (String) rma.get('underWarranty') == 'Y';
        rec.Return_to_Original_Order__c = (String) rma.get('returnToOriginalOrder') == 'Y';
        rec.Ship_from_Original_Order__c = (String) rma.get('shipFromOriginalOrder') == 'Y';
        rec.Ship_Immediate__c = (String) rma.get('shipImmediate') == 'Y';
        rec.Use_Quote_Pricing__c = (String) rma.get('useQuotePricing') == 'Y';

        // ─────────────────────────────
        // DATES
        // ─────────────────────────────
        rec.Last_Shipped_Date__c = parseDateTime((String) rma.get('lastShippedDate'));
        rec.Last_Updated_ERP__c = parseDateTime((String) rma.get('lastUpdatedDate'));

        // ─────────────────────────────
        // SYSTEM
        // ─────────────────────────────
        rec.contact_name__c = (String) rma.get('firstName');
        rec.Sync_Status__c = 'Success';
        rec.ERP_Processed__c = true;
        rec.ERP_Response__c = erpRes.rawBody;
    }


    // ── Utility ──────────────────────────────────────────────────────────────

    private static List<String> splitName(String fullName) {
        if (String.isBlank(fullName)) {
            return new List<String>{ '', '' };
        }
        Integer spaceIdx = fullName.indexOf(' ');
        if (spaceIdx == -1) {
            return new List<String>{ fullName, '' };
        }
        return new List<String>{
            fullName.substring(0, spaceIdx),
            fullName.substring(spaceIdx + 1)
        };
    }

    private static String mapStatus(String erpStatus){
        if (erpStatus == 'O') return 'Open';
        if (erpStatus == 'R') return 'Received';
        if (erpStatus == 'C') return 'Closed';
        if (erpStatus == 'X') return 'Cancelled/Void';
        if (erpStatus == 'H') return 'On hold';
        return null;
    }

    private static String mapType(String erpType){
        if (erpType == 'C') return 'Credit';
        if (erpType == 'F') return 'Repair';
        if (erpType == 'R') return 'Replace';
        if (erpType == 'E') return 'Evaluation';    
        return null;
    }

    private static Datetime parseDateTime(String value) {
        if (String.isBlank(value)) return null;
        try {
            return Datetime.valueOf(value);
        } catch (Exception e) {
            return null;
        }
    }

    // ── Inner Wrappers ───────────────────────────────────────────────────────

    /** Internal ERP response wrapper. */
    @TestVisible
    private class ERPResponse {
        public Integer statusCode;
        public String  rawBody;
        public Boolean success      = false;
        public String  rmaId;
        public String  errorMessage;
    }

    /** Custom exception for controlled error propagation. */
    public class RMAException extends Exception {}
}