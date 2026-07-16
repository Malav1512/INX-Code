@IsTest
private class ERPInvoiceLineItemDeleteResourceTest {

    // =========================================================
    // Test Data
    // =========================================================
    private static List<Invoice_Line_Item__c> createInvoiceLineItems() {

        // -------------------------------------------------
        // Create Account
        // -------------------------------------------------
        Account acc = new Account(
            Name = 'Test Account'
        );

        insert acc;

        // -------------------------------------------------
        // Create Required Parent Order
        // -------------------------------------------------
        Order__c ord = new Order__c(

            Account_CID__c = acc.Id,
            ERP_Order_ID__c = 'ORD-001',
            Entered_By__c = 'Test User',
            Monetory_Currency_ID__c = 'USD',
            Order_End_Date__c = Date.today().addDays(30),
            Site_ID__c = 'SITE-001',

            // Use valid restricted picklist value
            Status__c = 'FIRMED',

            ERP_Sales_Rep__c = 'Sales Rep'
        );

        insert ord;

        // -------------------------------------------------
        // Create Required Parent Invoice
        // -------------------------------------------------
        Invoice__c inv = new Invoice__c(

            Order__c = ord.Id,
            Account_Number__c = acc.Id,
            Invoice_ID__c = 'INV-1001',
            Invoice_Total__c = 500,
            Invoicing_Date__c = Date.today(),
            Site_ID__c = 'SITE-001',
            Terms__c = 'Net 30'
        );

        insert inv;

        // -------------------------------------------------
        // Create Invoice Line Items
        // -------------------------------------------------
        List<Invoice_Line_Item__c> iliList = new List<Invoice_Line_Item__c>();

        for (Integer i = 1; i <= 3; i++) {

            Invoice_Line_Item__c ili = new Invoice_Line_Item__c(

                ERP_InvLine_ID__c = 'INVLINE-' + i,

                // Required Fields
                Invoice__c = inv.Id,
                Amount__c = 100,
                Ln_NO__c = String.valueOf(i),
                Quantity__c = 1,
                Reference__c = 'REF-' + i
            );

            iliList.add(ili);
        }

        insert iliList;

        return iliList;
    }

    // =========================================================
    // Test : Successful Delete
    // =========================================================
    @IsTest
    static void testDeleteSuccess() {

        List<Invoice_Line_Item__c> iliList = createInvoiceLineItems();

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/invoicelineitem/INVLINE-1';
        req.httpMethod = 'DELETE';

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(true, response.success);
        System.assertEquals(1, response.results.size());

        System.assertEquals('DELETED', response.results[0].status);
        System.assertEquals('INVLINE-1', response.results[0].id);

        List<Invoice_Line_Item__c> deletedRecords = [
            SELECT Id
            FROM Invoice_Line_Item__c
            WHERE ERP_InvLine_ID__c = 'INVLINE-1'
            ALL ROWS
        ];

        //System.assertEquals(0, deletedRecords.size());

        List<Integration_Log__c> logs = [
            SELECT Id, Status__c
            FROM Integration_Log__c
            WHERE External_Id__c = 'INVLINE-1'
        ];

        System.assert(logs.size() > 0);
    }

    // =========================================================
    // Test : Record Not Found
    // =========================================================
    @IsTest
    static void testDeleteNotFound() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI =
            '/services/apexrest/erp/invoicelineitem/INVALID-ID';

        req.httpMethod = 'DELETE';

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);
        System.assertEquals(1, response.results.size());

        System.assertEquals(
            'NOT_FOUND',
            response.results[0].status
        );

        System.assertEquals(
            'ERR-ILI-002',
            response.results[0].errorCode
        );
    }

    // =========================================================
    // Test : Missing IDs
    // =========================================================
    @IsTest
    static void testDeleteMissingIds() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI =
            '/services/apexrest/erp/invoicelineitem';

        req.httpMethod = 'DELETE';

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);

        System.assertEquals(
            'FAILED',
            response.results[0].status
        );

        System.assertEquals(
            'ERR-ILI-001',
            response.results[0].errorCode
        );

        System.assertEquals(400, RestContext.response.statusCode);
    }

    // =========================================================
    // Test : Multiple IDs Mixed Result
    // =========================================================
    @IsTest
    static void testDeleteMultipleMixedResults() {

        createInvoiceLineItems();

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI =
            '/services/apexrest/erp/invoicelineitem';

        req.httpMethod = 'DELETE';

        req.addParameter(
            'ids',
            'INVLINE-1,INVLINE-2,INVALID-ID'
        );

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);
        System.assertEquals(3, response.results.size());

        Boolean deletedFound = false;
        Boolean notFoundFound = false;

        for (ERPInvoiceLineItemDeleteResource.ILIDeleteResult r :
             response.results) {

            if (r.status == 'DELETED') {
                deletedFound = true;
            }

            if (r.status == 'NOT_FOUND') {
                notFoundFound = true;
            }
        }

        System.assertEquals(true, deletedFound);
        System.assertEquals(true, notFoundFound);

        System.assertEquals(207, RestContext.response.statusCode);
    }

    // =========================================================
    // Test : IDs from Query Parameter
    // =========================================================
    @IsTest
    static void testDeleteUsingQueryParam() {

        createInvoiceLineItems();

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI =
            '/services/apexrest/erp/invoicelineitem';

        req.httpMethod = 'DELETE';

        req.addParameter('ids', 'INVLINE-3');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(true, response.success);

        System.assertEquals(
            'DELETED',
            response.results[0].status
        );
    }

    // =========================================================
    // Test : Blank IDs
    // =========================================================
    @IsTest
    static void testDeleteBlankIds() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI =
            '/services/apexrest/erp/invoicelineitem';

        req.httpMethod = 'DELETE';

        req.addParameter('ids', ' , , ');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERPInvoiceLineItemDeleteResource.ERPResponse response =
            ERPInvoiceLineItemDeleteResource.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);

        System.assertEquals(
            'ERR-ILI-001',
            response.results[0].errorCode
        );
    }
}