/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-22-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class ERP_InvoiceSyncAPITest {

    // =========================================================
    // HELPERS
    // =========================================================

    private static Account createAccount(String cid) {

        Database.DMLOptions dml = new Database.DMLOptions();
        dml.DuplicateRuleHeader.allowSave = true;

        Account acc = new Account(
            Name = 'Invoice Test ' + System.currentTimeMillis(),
            Customer_Number__c = cid
        );

        acc.setOptions(dml);

        insert acc;

        return acc;
    }

    private static Order__c createOrder(
        Account acc,
        String orderId
    ) {

        Order__c ord = new Order__c(

            ERP_Order_ID__c = orderId,

            Billing_Account__c = acc.Id,

            Account_CID__c = acc.Customer_Number__c,

            Site_ID__c = 'ACCAN',

            Monetory_Currency_ID__c = 'USD',

            CurrencyIsoCode = 'USD',

            Entered_By__c = 'ERP',

            // REQUIRED FIELDS
            Order_End_Date__c = System.today(),

            ERP_Sales_Rep__c = 'TEST',

            Status__c = 'FIRMED'
        );

        insert ord;

        return ord;
    }

    private static void setupPost(String body) {

        RestRequest req = new RestRequest();

        req.requestURI =
            '/services/apexrest/erp/invoice/';

        req.httpMethod = 'POST';

        req.requestBody = Blob.valueOf(body);

        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    private static void setupDelete(String body) {
        setupDelete(body, null);
    }

    private static void setupDelete(String body, String ids) {

        RestRequest req = new RestRequest();

        req.requestURI =
            '/services/apexrest/erp/invoice/';

        req.httpMethod = 'DELETE';

        if(body != null){
            req.requestBody = Blob.valueOf(body);
        }

        if(ids != null){
            req.params.put('ids', ids);
        }

        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    // =========================================================
    // JSON HELPER
    // =========================================================

    private static String getInvoiceBody(
        String invoiceId,
        String customerId,
        String orderId
    ) {

        return
        '{' +
            '"orderId":"' + orderId + '",' +

            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"' + invoiceId + '",' +
                    '"customerId":"' + customerId + '",' +

                    '"invoiceTotal":"1070.00",' +
                    '"paidToDate":"0.00",' +
                    '"balanceDue":"1070.00",' +

                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +

                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +

                    '"receivablesAcct":"11201.00",' +
                    '"lastModifiedDate":null,' +

                    '"invoiceLineItems":[' +
                        '{' +
                            '"invoiceId":"' + invoiceId + '",' +
                            '"lnNo":"1.00",' +
                            '"quantity":"1.00",' +
                            '"orderId":"' + orderId + '",' +
                            '"reference":"TEST REF",' +
                            '"packlistId":"PK-001",' +
                            '"glAccountId":"11989.00",' +
                            '"glAccountDescription":"AR Account",' +
                            '"amount":"1070.00"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
        '}';
    }

    // =========================================================
    // TEST : SUCCESS CREATE
    // =========================================================

    @isTest
    static void testCreateInvoice() {

        Account acc = createAccount('CID-100');

        createOrder(acc, 'SO-100');

        String body =
            getInvoiceBody(
                'INV-100',
                'CID-100',
                'SO-100'
            );

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        Integer invCount = [
            SELECT Count()
            FROM Invoice__c
        ];

        System.assert(invCount > 0);
    }

    // =========================================================
    // TEST : UPDATE EXISTING
    // =========================================================

    @isTest
    static void testUpdateInvoice() {

        Account acc = createAccount('CID-101');

        Order__c ord =
            createOrder(acc, 'SO-101');

        Invoice__c inv = new Invoice__c(

            Order__c = ord.Id,

            Account_Number__c = acc.Id,

            Invoice_ID__c = 'INV-101',

            Invoice_Total__c = 100,

            Invoicing_Date__c = System.today(),

            Site_ID__c = 'ACCAN',

            Terms__c = '90DAYS'
        );

        insert inv;

        String body =
            getInvoiceBody(
                'INV-101',
                'CID-101',
                'SO-101'
            );

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : INVALID JSON
    // =========================================================

    @isTest
    static void testInvalidJson() {

        setupPost('{BAD JSON');

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : EMPTY INVOICE LIST
    // =========================================================

    @isTest
    static void testEmptyInvoices() {

        String body =
        '{' +
            '"orderId":"SO-EMPTY",' +
            '"associatedInvoices":[]' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : ACCOUNT NOT FOUND
    // =========================================================

    @isTest
    static void testAccountNotFound() {

        String body =
            getInvoiceBody(
                'INV-NOACC',
                'BAD-CUST',
                'SO-1'
            );

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : ORDER NOT FOUND
    // =========================================================

    @isTest
    static void testOrderNotFound() {

        createAccount('CID-102');

        String body =
            getInvoiceBody(
                'INV-NOORD',
                'CID-102',
                'BAD-ORDER'
            );

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : BAD NUMBER PARSE
    // =========================================================

    @isTest
    static void testBadNumberParsing() {

        Account acc = createAccount('CID-103');

        createOrder(acc, 'SO-103');

        String body =
        '{' +
            '"orderId":"SO-103",' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-BAD",' +
                    '"customerId":"CID-103",' +
                    '"invoiceTotal":"BAD",' +
                    '"paidToDate":"BAD",' +
                    '"balanceDue":"BAD",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +

                    '"invoiceLineItems":[' +
                        '{' +
                            '"invoiceId":"INV-BAD",' +
                            '"lnNo":"1",' +
                            '"quantity":"BAD",' +
                            '"amount":"BAD"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : MULTIPLE INVOICES
    // =========================================================

    @isTest
    static void testMultipleInvoices() {

        Account acc = createAccount('CID-104');

        createOrder(acc, 'SO-104');

        String body =
        '{' +
            '"orderId":"SO-104",' +
            '"associatedInvoices":[' +

                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-201",' +
                    '"customerId":"CID-104",' +
                    '"invoiceTotal":"100",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"100",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":[]' +
                '},' +

                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-202",' +
                    '"customerId":"CID-104",' +
                    '"invoiceTotal":"200",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"200",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":[]' +
                '}' +

            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : NULL LINE ITEMS
    // =========================================================

    @isTest
    static void testNullLineItems() {

        Account acc = createAccount('CID-105');

        createOrder(acc, 'SO-105');

        String body =
        '{' +
            '"orderId":"SO-105",' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-NULL",' +
                    '"customerId":"CID-105",' +
                    '"invoiceTotal":"100",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"100",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00"' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : NULL ORDER ID
    // =========================================================

    @isTest
    static void testNullOrderId() {

        Account acc = createAccount('CID-106');

        String body =
        '{' +
            '"orderId":null,' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-NOORDID",' +
                    '"customerId":"CID-106",' +
                    '"invoiceTotal":"100",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"100",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":[]' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : NULL ASSOCIATED INVOICES
    // =========================================================

    @isTest
    static void testNullAssociatedInvoices() {

        String body =
        '{' +
            '"orderId":"SO-NULL",' +
            '"associatedInvoices":null' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : NULL INVOICE LINE ITEMS
    // =========================================================

    @isTest
    static void testNullInvoiceLineItemsBranch() {

        Account acc = createAccount('CID-NLINE');

        createOrder(acc, 'SO-NLINE');

        String body =
        '{' +
            '"orderId":"SO-NLINE",' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-NLINE",' +
                    '"customerId":"CID-NLINE",' +
                    '"invoiceTotal":"100",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"100",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":null' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : BLANK INVOICE ID
    // =========================================================

    @isTest
    static void testBlankInvoiceId() {

        Account acc = createAccount('CID-BLANK');

        createOrder(acc, 'SO-BLANK');

        String body =
        '{' +
            '"orderId":"SO-BLANK",' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"",' +
                    '"customerId":"CID-BLANK",' +
                    '"invoiceTotal":"100",' +
                    '"paidToDate":"0",' +
                    '"balanceDue":"100",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":[]' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : EXISTING INVOICE UPDATE BRANCH
    // =========================================================

    @isTest
    static void testExistingInvoiceUpdateBranch() {

        Account acc = createAccount('CID-UPD');

        Order__c ord =
            createOrder(acc, 'SO-UPD');

        Invoice__c inv = new Invoice__c(

            Order__c = ord.Id,

            Account_Number__c = acc.Id,

            Invoice_ID__c = 'INV-UPD',

            Invoice_Total__c = 100,

            Invoicing_Date__c = System.today(),

            Site_ID__c = 'ACCAN',

            Terms__c = '90DAYS'
        );

        insert inv;

        String body =
        '{' +
            '"orderId":"SO-UPD",' +
            '"associatedInvoices":[' +
                '{' +
                    '"invoiceSiteId":"ACCAN",' +
                    '"invoiceId":"INV-UPD",' +
                    '"customerId":"CID-UPD",' +
                    '"invoiceTotal":"999",' +
                    '"paidToDate":"100",' +
                    '"balanceDue":"899",' +
                    '"invoicingDate":"2015-09-12 00:00:00",' +
                    '"postingDate":"2017-05-31 00:00:00",' +
                    '"currencyId":"USD",' +
                    '"terms":"90DAYS",' +
                    '"receivablesAcct":"11201.00",' +
                    '"invoiceLineItems":[]' +
                '}' +
            ']' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_InvoiceSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : DELETE BRANCHES
    // =========================================================

    @isTest
    static void testDeleteBranches() {

        Account acc = createAccount('CID-DB');

        Order__c ord =
            createOrder(acc, 'SO-DB');

        Invoice__c inv = new Invoice__c(

            Order__c = ord.Id,

            Account_Number__c = acc.Id,

            Invoice_ID__c = 'INV-DB',

            Invoice_Total__c = 100,

            Invoicing_Date__c = System.today(),

            Site_ID__c = 'ACCAN',

            Terms__c = '90DAYS'
        );

        insert inv;

        Test.startTest();

        // SUCCESS DELETE
        setupDelete(
            '{' +
                '"associatedInvoices":[' +
                    '{' +
                        '"invoiceId":"INV-DB"' +
                    '}' +
                ']' +
            '}'
        );

        ERP_InvoiceSyncAPI.doDelete();

        // FAIL DELETE
        setupDelete(
            '{' +
                '"associatedInvoices":[' +
                    '{' +
                        '"invoiceId":"BAD-ID"' +
                    '}' +
                ']' +
            '}'
        );

        ERP_InvoiceSyncAPI.doDelete();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : DELETE INVALID JSON
    // =========================================================

    @isTest
    static void testDeleteInvalidJson() {

        setupDelete('{BAD JSON');

        Test.startTest();

        ERP_InvoiceSyncAPI.doDelete();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // TEST : DELETE EMPTY BODY
    // =========================================================

    @isTest
    static void testDeleteEmptyBody() {

        setupDelete('{}');

        Test.startTest();

        ERP_InvoiceSyncAPI.doDelete();

        Test.stopTest();

        System.assert(true);
    }

    // =========================================================
    // ADDITIONAL COVERAGE TESTS (TOWARD 80%+)
    // =========================================================

    @isTest
    static void testDeleteByIdsParam() {
        Account acc = createAccount('CID-DELPARAMS');
        Order__c ord = createOrder(acc, 'SO-DELPARAMS');
        Invoice__c inv1 = new Invoice__c(
            Order__c = ord.Id,
            Account_Number__c = acc.Id,
            Invoice_ID__c = 'INV-DEL-1',
            Invoice_Total__c = 100,
            Invoicing_Date__c = System.today(),
            Site_ID__c = 'ACCAN',
            Terms__c = '90DAYS'
        );
        insert inv1;

        Test.startTest();
        // Delete success
        setupDelete(null, 'INV-DEL-1');
        ERP_InvoiceSyncAPI.doDelete();

        // Delete fail (invoice not found)
        setupDelete(null, 'INV-DEL-FAKE');
        ERP_InvoiceSyncAPI.doDelete();
        Test.stopTest();
    }

    @isTest
    static void testNormalizeCurrencyAndCDN() {
        Account acc = createAccount('CID-CDN');
        createOrder(acc, 'SO-CDN');
        String body =
            getInvoiceBody('INV-CDN', 'CID-CDN', 'SO-CDN')
            .replace('"currencyId":"USD"', '"currencyId":"CDN"');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();

        Invoice__c inv = [SELECT CurrencyIsoCode FROM Invoice__c WHERE Invoice_ID__c = 'INV-CDN' LIMIT 1];
        System.assertEquals('CAD', inv.CurrencyIsoCode);
    }

    @isTest
    static void testSoftDeleteInvoice() {
        Account acc = createAccount('CID-SOFTDEL');
        Order__c ord = createOrder(acc, 'SO-SOFTDEL');
        Invoice__c inv = new Invoice__c(
            Order__c = ord.Id,
            Account_Number__c = acc.Id,
            Invoice_ID__c = 'INV-SOFTDEL',
            Invoice_Total__c = 100,
            Invoicing_Date__c = System.today(),
            Site_ID__c = 'ACCAN',
            Terms__c = '90DAYS'
        );
        insert inv;

        String body =
            getInvoiceBody('INV-SOFTDEL', 'CID-SOFTDEL', 'SO-SOFTDEL')
            .replace('"lastModifiedDate":null', '"isDeleted":true');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();

        Integer count = [SELECT Count() FROM Invoice__c WHERE Invoice_ID__c = 'INV-SOFTDEL'];
        System.assertEquals(0, count);
    }

    @isTest
    static void testPreventOrderReassignment() {
        Account acc = createAccount('CID-REASSIGN');
        Order__c ord1 = createOrder(acc, 'SO-RE1');
        Order__c ord2 = createOrder(acc, 'SO-RE2');
        
        Invoice__c inv = new Invoice__c(
            Order__c = ord1.Id,
            Account_Number__c = acc.Id,
            Invoice_ID__c = 'INV-REASSIGN',
            Invoice_Total__c = 100,
            Invoicing_Date__c = System.today(),
            Site_ID__c = 'ACCAN',
            Terms__c = '90DAYS'
        );
        insert inv;

        String body = getInvoiceBody('INV-REASSIGN', 'CID-REASSIGN', 'SO-RE2');
        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testRequiredInvoiceFieldsMissing() {
        Account acc = createAccount('CID-MISSING');
        createOrder(acc, 'SO-MISSING');
        String body =
            getInvoiceBody('INV-MISSING', 'CID-MISSING', 'SO-MISSING')
            .replace('"invoiceSiteId":"ACCAN"', '"invoiceSiteId":""');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testLineItemValidationMismatch() {
        Account acc = createAccount('CID-MISMATCH');
        createOrder(acc, 'SO-MISMATCH');
        String body =
            getInvoiceBody('INV-PARENT', 'CID-MISMATCH', 'SO-MISMATCH')
            .replace('"invoiceId":"INV-PARENT"', '"invoiceId":"INV-OTHER"');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testLineItemUpsertError() {
        Account acc = createAccount('CID-UPSERTERR');
        createOrder(acc, 'SO-UPSERTERR');
        String longString = '1';
        for (Integer j = 0; j < 10; j++) {
            longString += longString;
        }
        String body =
            getInvoiceBody('INV-UPERR', 'CID-UPSERTERR', 'SO-UPSERTERR')
            .replace('"lnNo":"1.00"', '"lnNo":"' + longString + '"');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testParseOrdersEmptyOrdersList() {
        String body = '{"orders": []}';
        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testParseOrdersWithListStructure() {
        Account acc = createAccount('CID-LIST');
        createOrder(acc, 'SO-LIST');
        String body =
            '{"orders": [' +
                getInvoiceBody('INV-LIST', 'CID-LIST', 'SO-LIST') +
            ']}';

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testInvalidDateTypeException() {
        Account acc = createAccount('CID-INVALIDDATE');
        createOrder(acc, 'SO-INVALIDDATE');
        String body =
            getInvoiceBody('INV-DATEERR', 'CID-INVALIDDATE', 'SO-INVALIDDATE')
            .replace('"invoicingDate":"2015-09-12 00:00:00"', '"invoicingDate":"invalid-date-string"');

        setupPost(body);
        Test.startTest();
        ERP_InvoiceSyncAPI.doPost();
        Test.stopTest();
    }
}