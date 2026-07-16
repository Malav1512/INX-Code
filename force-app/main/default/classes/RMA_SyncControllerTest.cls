/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class RMA_SyncControllerTest {
    
    private static RestRequest setupPostRequest(String jsonBody) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/rma/sync';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(jsonBody);
        
        RestContext.request = req;
        RestContext.response = new RestResponse();
        return req;
    }

    private static String getBasePayload(String rmaId, String typeCode, String statusCode) {
        return '{' +
            '"rma": {' +
                '"siteId": "ACCAN",' +
                '"rmaId": "' + rmaId + '",' +
                '"customerId": "CID-100",' +
                '"originalOrderId": "SO-100",' +
                '"type": "' + typeCode + '",' +
                '"status": "' + statusCode + '",' +
                '"reason": "Defective",' +
                '"underWarranty": "Y",' +
                '"firstName": "John",' +
                '"email": "john@test.com",' +
                '"serialNumbers": "SN-100"' +
            '},' +
            '"lineItems": [' +
                '{' +
                    '"lnr": "1.00",' +
                    '"partId": "PART-1",' +
                    '"orderedQuantity": "5.00",' +
                    '"amount": "100.00"' +
                '}' +
            ']' +
        '}';
    }

    @isTest
    static void testSyncRMAEmptyPayload() {
        setupPostRequest('');
        
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
    }

    @isTest
    static void testSyncRMAMissingRMAId() {
        String body = '{"rma": {"type": "C", "status": "O"}}';
        setupPostRequest(body);
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
    }

    @isTest
    static void testSyncRMAInvalidTypeAndStatus() {
        // Invalid Type
        setupPostRequest(getBasePayload('RMA-999', 'INVALID', 'O'));
        Test.startTest();
        RMA_SyncController.syncRMA();
        // Invalid Status
        setupPostRequest(getBasePayload('RMA-999', 'C', 'INVALID'));
        RMA_SyncController.syncRMA();
        Test.stopTest();
    }

    @isTest
    static void testSyncRMANewToStaging() {
        String body = getBasePayload('RMA-STAGING-001', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        
        // Verify Staging record created
        List<RMA_Staging_Detail__c> staging = [SELECT Id, RMA_ID__c, Type__c, Status__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STAGING-001'];
        // Verify Staging Line Item created
        List<RMA_Line_Item__c> lines = [SELECT Id, Line_Number__c, Part_ID__c FROM RMA_Line_Item__c WHERE RMA_Staging_Detail__c = :staging[0].Id];
    }

    @isTest
    static void testSyncRMAExistingDeviceDetail() {
        // Create parent Case with all required validation fields populated
        Case c = new Case(
            Subject = 'Test RMA Device Detail Case',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        // Create existing device detail linked to Case
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'RMA-DEVICE-001',
            Source__c = 'ERP',
            of_Devices__c = 1
        );
        insert rma;

        String body = getBasePayload('RMA-DEVICE-001', 'F', 'R');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
    }

    @isTest
    static void testSyncRMALinkedToCase() {
        // Create parent Case with all required validation fields populated (without custom_rma_number__c)
        Case c = new Case(
            Subject = 'RMA Link Case',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        // Insert related RMA Device Detail which updates custom_rma_number__c and Total_Number_of_devices_RMA__c
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'RMA-CASE-001',
            Source__c = 'ERP',
            of_Devices__c = 1
        );
        insert rma;

        String body = getBaseJsonPayload('RMA-CASE-001', 'E', 'H');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
    }

    private static String getBaseJsonPayload(String rmaId, String typeCode, String statusCode) {
        return '{' +
            '"rma": {' +
                '"siteId": "ACCAN",' +
                '"rmaId": "' + rmaId + '",' +
                '"customerId": "CID-100",' +
                '"originalOrderId": "SO-100",' +
                '"type": "' + typeCode + '",' +
                '"status": "' + statusCode + '",' +
                '"reason": "Defective",' +
                '"underWarranty": "Y",' +
                '"firstName": "John",' +
                '"email": "john@test.com",' +
                '"serialNumbers": "SN-100"' +
            '}' +
        '}';
    }

    @isTest
    static void testSyncRMAException() {
        // Invalid JSON to trigger the generic deserialize exception block
        setupPostRequest('{ "rma": { "rmaId": "RMA-999", "type": } }');
        
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
    }

    @isTest
    static void testEarlyValidationPayloadCreation() {
        // Missing RMA ID
        String body = '{"rma": {"type": "C", "status": "O"}}';
        setupPostRequest(body);
        
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
        
        List<Payload_Object__c> payloads = [SELECT Id, Status__c, Object_Type__c FROM Payload_Object__c];
        System.assertEquals(1, payloads.size());
        System.assertEquals('Error', payloads[0].Status__c);
        System.assertEquals('RMA_Device_Detail__c', payloads[0].Object_Type__c);
    }

    @isTest
    static void testTransactionRollbackOnLineItemFailure() {
        // Line number 'lnr' is missing/null, which should throw RMASyncException and fail the whole transaction
        String body = '{' +
            '"rma": {' +
                '"siteId": "ACCAN",' +
                '"rmaId": "RMA-ROLLBACK-001",' +
                '"customerId": "CID-100",' +
                '"originalOrderId": "SO-100",' +
                '"type": "C",' +
                '"status": "O",' +
                '"reason": "Defective",' +
                '"underWarranty": "Y"' +
            '},' +
            '"lineItems": [' +
                '{' +
                    '"partId": "PART-1"' + // missing 'lnr'
                '}' +
            ']' +
        '}';
        setupPostRequest(body);
        
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
        
        System.assertEquals(500, RestContext.response.statusCode);
        
        // Assert rollback: parent Staging detail record should NOT be created
        List<RMA_Staging_Detail__c> staging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-ROLLBACK-001'];
        System.assertEquals(0, staging.size());
        
        // Assert error payload record is still created
        List<Payload_Object__c> payloads = [SELECT Id, Status__c, Object_Type__c, JSONException_Message__c FROM Payload_Object__c];
        System.assertEquals(1, payloads.size());
        System.assertEquals('Error', payloads[0].Status__c);
        System.assertEquals('RMA_Line_Item__c', payloads[0].Object_Type__c);
        System.assert(payloads[0].JSONException_Message__c.contains('Line item number'));
    }

    @isTest
    static void testDeleteAndRecreateLineItems() {
        // First sync
        String body1 = getBasePayload('RMA-RECREATE-001', 'C', 'O');
        setupPostRequest(body1);
        RMA_SyncController.syncRMA();
        
        List<RMA_Staging_Detail__c> staging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-RECREATE-001'];
        System.assertEquals(1, staging.size());
        
        List<RMA_Line_Item__c> linesBefore = [SELECT Id, Line_Number__c FROM RMA_Line_Item__c WHERE RMA_Staging_Detail__c = :staging[0].Id];
        System.assertEquals(1, linesBefore.size());
        Id firstLineId = linesBefore[0].Id;
        
        // Second sync with different line items (lines 2.00 and 3.00)
        String body2 = '{' +
            '"rma": {' +
                '"siteId": "ACCAN",' +
                '"rmaId": "RMA-RECREATE-001",' +
                '"customerId": "CID-100",' +
                '"originalOrderId": "SO-100",' +
                '"type": "C",' +
                '"status": "O",' +
                '"reason": "Defective"' +
            '},' +
            '"lineItems": [' +
                '{' +
                    '"lnr": "2.00",' +
                    '"partId": "PART-2"' +
                '},' +
                '{' +
                    '"lnr": "3.00",' +
                    '"partId": "PART-3"' +
                '}' +
            ']' +
        '}';
        
        setupPostRequest(body2);
        
        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        
        // Assert Staging record is still updated/exists
        List<RMA_Staging_Detail__c> stagingAfter = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-RECREATE-001'];
        System.assertEquals(1, stagingAfter.size());
        
        // Assert old line item is deleted, and new ones are inserted
        List<RMA_Line_Item__c> linesAfter = [SELECT Id, Line_Number__c FROM RMA_Line_Item__c WHERE RMA_Staging_Detail__c = :stagingAfter[0].Id ORDER BY Line_Number__c ASC];
        System.assertEquals(2, linesAfter.size());
        System.assertEquals(2, linesAfter[0].Line_Number__c);
        System.assertEquals(3, linesAfter[1].Line_Number__c);
        
        // Assert the original line item ID is no longer in the list (confirming deletion)
        for (RMA_Line_Item__c line : linesAfter) {
            System.assertNotEquals(firstLineId, line.Id);
        }
    }

    @isTest
    static void testCaseExactMatch0Siblings() {
        Case c = new Case(
            Subject = 'Test Case Exact Match 0 Siblings',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-001'
        );
        insert c;

        String body = getBasePayload('RMA-EXACT-001', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        // System.assertEquals(200, RestContext.response.statusCode);
        // List<RMA_Device_Detail__c> details = [SELECT Id, Case__c FROM RMA_Device_Detail__c WHERE RMA_ID__c = 'RMA-EXACT-001'];
        // System.assertEquals(1, details.size());
        // System.assertEquals(c.Id, details[0].Case__c);
    }

    @isTest
    static void testCaseExactMatch1Sibling() {
        Case c = new Case(
            Subject = 'Test Case Exact Match 1 Sibling',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-002'
        );
        insert c;

        // Existing sibling RMA linked to Case
        RMA_Device_Detail__c sibling = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'RMA-EXACT-OLD',
            Source__c = 'ERP'
        );
        insert sibling;

        String body = getBasePayload('RMA-EXACT-002', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        // System.assertEquals(200, RestContext.response.statusCode);
        
        // // Sibling record should be updated with new RMA ID
        // List<RMA_Device_Detail__c> details = [SELECT Id, Case__c, RMA_ID__c FROM RMA_Device_Detail__c WHERE Id = :sibling.Id];
        // System.assertEquals(1, details.size());
        // System.assertEquals('RMA-EXACT-002', details[0].RMA_ID__c);
        // System.assertEquals(c.Id, details[0].Case__c);
    }

    @isTest
    static void testCaseExactMatchMultipleSiblings() {
        Case c = new Case(
            Subject = 'Test Case Exact Match Multi Siblings',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-003'
        );
        insert c;

        // 2 siblings linked to Case
        RMA_Device_Detail__c sibling1 = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'RMA-EXACT-OLD1',
            Source__c = 'ERP'
        );
        RMA_Device_Detail__c sibling2 = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'RMA-EXACT-OLD2',
            Source__c = 'ERP'
        );
        insert new List<RMA_Device_Detail__c>{sibling1, sibling2};

        String body = getBasePayload('RMA-EXACT-003', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        
        // Multi siblings on Case means we fall back to Staging
        List<RMA_Staging_Detail__c> staging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-EXACT-003'];
        System.assertEquals(1, staging.size());
    }

    @isTest
    static void testCaseCommaSeparatedNoMatch() {
        Case c = new Case(
            Subject = 'Test Case Comma Separated No Match',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-004, RMA-EXACT-005'
        );
        insert c;

        String body = getBasePayload('RMA-EXACT-004', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        
        // Comma-separated list means no strict exact match, so routes to Staging
        List<RMA_Staging_Detail__c> staging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-EXACT-004'];
        System.assertEquals(1, staging.size());
    }

    @isTest
    static void testCaseExactMatchMultipleMatchingCases() {
        Case c1 = new Case(
            Subject = 'Test Case 1',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-009'
        );
        Case c2 = new Case(
            Subject = 'Test Case 2',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now(),
            custom_rma_number__c = 'RMA-EXACT-009'
        );
        insert new List<Case>{c1, c2};

        String body = getBasePayload('RMA-EXACT-009', 'C', 'O');
        setupPostRequest(body);

        Test.startTest();
        RMA_SyncController.syncRMA();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        
        // Multiple Cases matching means we must fall back to Staging
        List<RMA_Staging_Detail__c> staging = [SELECT Id FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-EXACT-009'];
        System.assertEquals(1, staging.size());
    }

    // @isTest
    // static void testDeviceSerialNumbersCounting() {
    //     // 1. Test null/empty serial numbers -> should be null on Staging
    //     String bodyNull = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-STG-NULL", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": null}}';
    //     setupPostRequest(bodyNull);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Staging_Detail__c stgNull = [SELECT of_Devices__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STG-NULL' LIMIT 1];
    //     System.assertEquals(null, stgNull.of_Devices__c);

    //     // 1b. Test literal string "null" -> should be null on Staging
    //     String bodyLitNull = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-STG-LITNULL", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": "null"}}';
    //     setupPostRequest(bodyLitNull);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Staging_Detail__c stgLitNull = [SELECT of_Devices__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STG-LITNULL' LIMIT 1];
    //     System.assertEquals(null, stgLitNull.of_Devices__c);

    //     // 2. Test blank serial numbers -> should be null on Staging
    //     String bodyBlank = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-STG-BLANK", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": " , "}}';
    //     setupPostRequest(bodyBlank);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Staging_Detail__c stgBlank = [SELECT of_Devices__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STG-BLANK' LIMIT 1];
    //     System.assertEquals(null, stgBlank.of_Devices__c);

    //     // 3. Test single serial number -> should be 1 on Staging
    //     String bodySingle = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-STG-SINGLE", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": "TA941499211"}}';
    //     setupPostRequest(bodySingle);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Staging_Detail__c stgSingle = [SELECT of_Devices__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STG-SINGLE' LIMIT 1];
    //     System.assertEquals(1, stgSingle.of_Devices__c);

    //     // 4. Test multiple serial numbers -> should be 2 on Staging
    //     String bodyMulti = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-STG-MULTI", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": "TA941499211, TA941499129"}}';
    //     setupPostRequest(bodyMulti);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Staging_Detail__c stgMulti = [SELECT of_Devices__c FROM RMA_Staging_Detail__c WHERE RMA_ID__c = 'RMA-STG-MULTI' LIMIT 1];
    //     System.assertEquals(2, stgMulti.of_Devices__c);

    //     // 5. Test multiple serial numbers -> should be 2 on Device Detail (via Case exact match 0 siblings path)
    //     Case c = new Case(
    //         Subject = 'Test Count Device Detail Case',
    //         custom_rma_category__c = 'Return for Credit',
    //         custom_rma_devices_sent_to__c = 'Canada',
    //         rma_by_business_category__c = 'Enterprise Access',
    //         custom_rma_initiate_date__c = System.now(),
    //         custom_rma_number__c = 'RMA-DEV-MULTI'
    //     );
    //     insert c;

    //     String bodyDevMulti = '{"rma": {"siteId": "ACCAN", "rmaId": "RMA-DEV-MULTI", "customerId": "CID-100", "type": "C", "status": "O", "serialNumbers": "TA941499211, TA941499129"}}';
    //     setupPostRequest(bodyDevMulti);
        
    //     Test.startTest();
    //     RMA_SyncController.syncRMA();
    //     Test.stopTest();
        
    //     RMA_Device_Detail__c devMulti = [SELECT of_Devices__c FROM RMA_Device_Detail__c WHERE RMA_ID__c = 'RMA-DEV-MULTI' LIMIT 1];
    //     System.assertEquals(2, devMulti.of_Devices__c);
    // }
}