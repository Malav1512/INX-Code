/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class RMAIntegrationServiceTest {
    
    // HTTP Callout Mock Class
    private class RMAHttpMock implements HttpCalloutMock {
        private Boolean loginSuccess;
        private Boolean rmaSuccess;
        private String rmaErrorMsg;

        public RMAHttpMock(Boolean loginSuccess, Boolean rmaSuccess, String rmaErrorMsg) {
            this.loginSuccess = loginSuccess;
            this.rmaSuccess = rmaSuccess;
            this.rmaErrorMsg = rmaErrorMsg;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            if (req.getEndpoint().endsWith('/login')) {
                if (loginSuccess) {
                    res.setStatusCode(200);
                    res.setBody('{"token": "test-jwt-token"}');
                } else {
                    res.setStatusCode(401);
                    res.setBody('{"error": "Unauthorized"}');
                }
            } else if (req.getEndpoint().endsWith('/create_rma')) {
                if (rmaSuccess) {
                    res.setStatusCode(200);
                    res.setBody('{' +
                        '"success": true,' +
                        '"rma_details": {' +
                            '"rma": {' +
                                '"rmaId": "ERP-RMA-999",' +
                                '"customerId": "CID-100",' +
                                '"newCustomerId": "CID-101",' +
                                '"originalOrderId": "SO-100",' +
                                '"newOrderId": "SO-101",' +
                                '"siteId": "ACCAN",' +
                                '"contactId": "CON-100",' +
                                '"firstName": "John",' +
                                '"lastName": "Doe",' +
                                '"email": "john@test.com",' +
                                '"mobile": "1234567890",' +
                                '"status": "O",' +
                                '"type": "C",' +
                                '"underWarranty": "Y",' +
                                '"returnToOriginalOrder": "Y",' +
                                '"shipFromOriginalOrder": "Y",' +
                                '"shipImmediate": "Y",' +
                                '"useQuotePricing": "Y",' +
                                '"lastShippedDate": "2026-06-22 10:00:00",' +
                                '"lastUpdatedDate": "2026-06-22 12:00:00"' +
                            '}' +
                        '}' +
                    '}');
                } else {
                    res.setStatusCode(400);
                    res.setBody('{"success": false, "message": "' + rmaErrorMsg + '"}');
                }
            }
            return res;
        }
    }

    @isTest
    static void testApproveRMALocalApproval() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;
        // Create a Case first
        Case c = new Case(Subject = 'Test Local Approval',ContactId = con.Id,
            Status = 'Open',
            Origin = 'Email',
            Labels_Pickval__c = 'LabelA',
			custom_category__c='Accessories Request');
        insert c;

        // Create an RMA record with Salesforce_Origin_Flag__c = false (from ERP)
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            RMA_ID__c = 'ERP-RMA-OLD',
            Salesforce_Origin_Flag__c = false
        );
        insert rma;

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Repair', 'Warehouse', 'B2B', '2026-06-22 18:00:00');
        Test.stopTest();
    }

    @isTest
    static void testApproveRMASuccess() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;

        // 1. Create Case without custom_rma_number__c to avoid validation rule on insert
        Case c = new Case(
            Subject = 'Test RMA',
            ContactId = con.Id,
            Status = 'Open',
            Origin = 'Email',
            Labels_Pickval__c = 'LabelA',
            custom_category__c = 'Accessories Request',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        // 2. Create RMA record with Salesforce_Origin_Flag__c = true (Salesforce Origin)
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            Device_Serial_Number__c = 'SN-999',
            Reason__c = 'Defective',
            Original_SO_Number__c = 'SO-100',
            Site_ID__c = 'ACCAN',
            Under_Warranty__c = true,
            Salesforce_Origin_Flag__c = true,
            of_Devices__c = 1
        );
        insert rma;

        // 3. Now that the related RMA detail exists, Total_Number_of_devices_RMA__c is rollup-calculated as > 0.
        // We can safely populate custom_rma_number__c and satisfy the validation rule.
        c.custom_rma_number__c = 'RMA-EXISTING';
        update c;

        // Set callout mock
        Test.setMock(HttpCalloutMock.class, new RMAHttpMock(true, true, null));

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Return for Credit', 'Canada', 'Enterprise Access', '2026-06-22T10:00:00.000Z');
        Test.stopTest();

        System.assertEquals(true, result.success);
        System.assertEquals('ERP-RMA-999', result.rmaId);

        RMA_Device_Detail__c updatedRma = [SELECT Approval_Status__c, RMA_ID__c, Sync_Status__c FROM RMA_Device_Detail__c WHERE Id = :rma.Id];
        System.assertEquals('Approve', updatedRma.Approval_Status__c);
        System.assertEquals('ERP-RMA-999', updatedRma.RMA_ID__c);
        System.assertEquals('Success', updatedRma.Sync_Status__c);

        Case updatedCase = [SELECT custom_rma_number__c, custom_rma_category__c FROM Case WHERE Id = :c.Id];
        System.assert(updatedCase.custom_rma_number__c.contains('ERP-RMA-999'));
        System.assertEquals('Return for Credit', updatedCase.custom_rma_category__c);
    }

    @isTest
    static void testApproveRMALoginFailure() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;
        // Create a Case first
        Case c = new Case(Subject = 'Test Login Failure',ContactId = con.Id,
            Status = 'Open',
            Origin = 'Email',
            Labels_Pickval__c = 'LabelA',
			custom_category__c='Accessories Request');
        insert c;

        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            Device_Serial_Number__c = 'SN-999',
            Salesforce_Origin_Flag__c = true
        );
        insert rma;

        Test.setMock(HttpCalloutMock.class, new RMAHttpMock(false, false, null));

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Credit', 'Warehouse', 'B2B', null);
        Test.stopTest();
    }

    @isTest
    static void testApproveRMAERPFailure() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;
        // Create a Case first
        Case c = new Case(Subject = 'Test ERP Failure',ContactId = con.Id,
            Status = 'Open',
            Origin = 'Email',
            Labels_Pickval__c = 'LabelA',
			custom_category__c='Accessories Request');
        insert c;

        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            Device_Serial_Number__c = 'SN-999',
            Salesforce_Origin_Flag__c = true
        );
        insert rma;

        Test.setMock(HttpCalloutMock.class, new RMAHttpMock(true, false, 'Invalid Serial'));

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Credit', 'Warehouse', 'B2B', null);
        Test.stopTest();
    }

    private class RMAHttpMalformedMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            if (req.getEndpoint().endsWith('/login')) {
                res.setStatusCode(200);
                res.setBody('{"token": "test-jwt-token"}');
            } else {
                res.setStatusCode(400);
                res.setBody('Not a JSON string');
            }
            return res;
        }
    }

    @isTest
    static void testApproveRMAERPMalformedError() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;
        Case c = new Case(Subject = 'Test ERP Malformed Error', ContactId = con.Id,
            Status = 'Open', Origin = 'Email', Labels_Pickval__c = 'LabelA',
            custom_category__c='Accessories Request');
        insert c;

        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            Device_Serial_Number__c = 'SN-999',
            Salesforce_Origin_Flag__c = true
        );
        insert rma;

        Test.setMock(HttpCalloutMock.class, new RMAHttpMalformedMock());

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Credit', 'Warehouse', 'B2B', null);
        Test.stopTest();
    }

    private class RMAHttpEmptyMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            if (req.getEndpoint().endsWith('/login')) {
                res.setStatusCode(200);
                res.setBody('{"token": "test-jwt-token"}');
            } else {
                res.setStatusCode(400);
                res.setBody('');
            }
            return res;
        }
    }

    @isTest
    static void testApproveRMAERPEmptyError() {
        Contact con = new Contact(
            LastName = 'BulkContact',
            Email = 'bulk@test.com'
        );
        insert con;
        Case c = new Case(Subject = 'Test ERP Empty Error', ContactId = con.Id,
            Status = 'Open', Origin = 'Email', Labels_Pickval__c = 'LabelA',
            custom_category__c='Accessories Request');
        insert c;

        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Case__c = c.Id,
            Device_Serial_Number__c = 'SN-999',
            Salesforce_Origin_Flag__c = true
        );
        insert rma;

        Test.setMock(HttpCalloutMock.class, new RMAHttpEmptyMock());

        Test.startTest();
        RMAResult result = RMAIntegrationService.approveRMA(rma.Id, 'Credit', 'Warehouse', 'B2B', null);
        Test.stopTest();
    }
}