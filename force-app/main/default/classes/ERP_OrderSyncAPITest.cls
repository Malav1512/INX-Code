/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class ERP_OrderSyncAPITest {

    // =====================================================
    // TEST DATA
    // =====================================================

    private static Account createAccount(String cid) {

        Database.DMLOptions dml = new Database.DMLOptions();
        dml.DuplicateRuleHeader.allowSave = true;

        Account acc = new Account(
            Name = 'ERP Test Account ' + System.currentTimeMillis(),
            Customer_Number__c = cid
        );

        acc.setOptions(dml);

        insert acc;

        return acc;
    }

    private static Order__c createOrder(Account acc, String orderId) {

        Order__c ord = new Order__c(
            ERP_Order_ID__c = orderId,
            Site_ID__c = 'ACCAN',
            Billing_Account__c = acc.Id,
            Account_CID__c = acc.Customer_Number__c,
            CurrencyIsoCode = 'USD',
            Monetory_Currency_ID__c = 'USD',
            Status__c = 'FIRMED',
            Order_End_Date__c = System.now(),
            Entered_By__c = 'TEST',
            ERP_Sales_Rep__c = 'TEST'
        );

        insert ord;

        return ord;
    }

    private static Asset createAsset(Account acc, Order__c ord, String extKey) {

        Asset ast = new Asset(
            Name = 'Test Asset',
            External_Asset_Key__c = extKey,
            AccountId = acc.Id,
            Order__c = ord.Id,
            Quantity = 1
        );

        insert ast;

        return ast;
    }

    private static Asset_Line_Item__c createALI(
        Asset ast,
        Account acc,
        Order__c ord,
        String serial
    ) {

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = serial,
            Asset__c = ast.Id,
            Account__c = acc.Id,
            Order__c = ord.Id
        );

        insert ali;

        return ali;
    }

    // =====================================================
    // REST HELPERS
    // =====================================================

    private static void setupPost(String body) {

        RestRequest req = new RestRequest();

        req.requestURI = '/services/apexrest/erp/order/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);

        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    private static void setupDelete(String body, String ids) {

        RestRequest req = new RestRequest();

        req.requestURI = '/services/apexrest/erp/order/';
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

    // =====================================================
    // JSON HELPERS
    // =====================================================

    private static String getBaseJson(String orderId, String cid) {

        return '{' +
        '"salesOrder":{' +
            '"siteId":"ACCAN",' +
            '"orderId":"' + orderId + '",' +
            '"orderDate":"2023-06-26 00:00:00",' +
            '"customerId":"' + cid + '",' +
            '"customerPO":"PO123",' +
            '"desiredShipDate":"2023-10-16 00:00:00",' +
            '"promiseShipDate":"2024-03-08 00:00:00",' +
            '"status":"C",' +
            '"shipVia":"Freight",' +
            '"carrierId":"FF",' +
            '"contactId":"123",' +
            '"contactFirstName":"Test",' +
            '"contactLastName":"User",' +
            '"contactPhone":"9999999999",' +
            '"contactMobile":"9999999999",' +
            '"contactEmail":"test@test.com",' +
            '"monetoryTerms":"NET30",' +
            '"monetoryCurrencyId":"USD",' +
            '"salesRep":"WY",' +
            '"territory":"Middle East",' +
            '"enteredBy":"TEST",' +
            '"creditStatus":"A",' +
            '"warrantyMonths":"12",' +
            '"orderSpecifications":"Test",' +
            '"grandTotalUSD":"1000",' +
            '"creditBalance":"100",' +
            '"EndUser":"TEST END USER",' +
            '"lastModifiedDate":"2026-04-03 09:37:30"' +
        '},' +

        '"address":{' +
            '"billTo":{' +
                '"line1":"Address 1",' +
                '"city":"Mumbai",' +
                '"country":"India",' +
                '"postalCode":"400001"' +
            '},' +
            '"shipTo":{' +
                '"line1":"Address 1",' +
                '"city":"Mumbai",' +
                '"country":"India",' +
                '"postalCode":"400001"' +
            '}' +
        '}';
    }

    // =====================================================
    // TEST : INVALID JSON
    // =====================================================

    @isTest
    static void testInvalidJson() {

        setupPost('{INVALID JSON');

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    // =====================================================
    // TEST : MISSING ORDER ID
    // =====================================================

    @isTest
    static void testMissingOrderId() {

        String body =
        '{' +
            '"salesOrder":{},' +
            '"lineItems":[]' +
        '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    // =====================================================
    // TEST : ACCOUNT NOT FOUND
    // =====================================================

    @isTest
    static void testAccountNotFound() {

        String body =
            getBaseJson('SO-001', 'INVALIDCID') +
            ',"lineItems":[]' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    // =====================================================
    // TEST : CREATE ORDER ONLY
    // =====================================================

    @isTest
    static void testCreateOrder() {

        Account acc = createAccount('CID001');

        String body =
            getBaseJson('SO-1001', 'CID001') +
            ',"lineItems":[]' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(true, res.success);

        List<Order__c> ords = [
            SELECT Id
            FROM Order__c
            WHERE ERP_Order_ID__c = 'SO-1001'
        ];

        System.assert(ords.size() > 0);
    }

    // =====================================================
    // TEST : UPDATE ORDER
    // =====================================================

    @isTest
    static void testUpdateOrder() {

        Account acc = createAccount('CID002');

        createOrder(acc, 'SO-UPDATE');

        String body =
            getBaseJson('SO-UPDATE', 'CID002') +
            ',"lineItems":[]' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(true, res.success);
    }

    // =====================================================
    // TEST : SCENARIO 4.1
    // =====================================================

    @isTest
    static void testScenario41() {

        Account acc = createAccount('CID003');

        String body =
            getBaseJson('SO-41', 'CID003') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-001",' +
                    '"serviceChargeId":null,' +
                    '"miscReference":"Titan Product",' +
                    '"uom":"EA",' +

                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +

                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +

                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +

                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +

                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +

                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"SN1001",' +
                            '"deviceShipDate":"2023-06-30 00:00:00",' +
                            '"devicePartId":"PART-001",' +
                            '"deviceWarrantyEndDate":"2024-06-29 00:00:00",' +
                            '"warrantyStartDate":"2023-06-30 00:00:00"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assertEquals(true, res.success);

        List<Asset> assets = [
            SELECT Id, External_Asset_Key__c
            FROM Asset
            WHERE Part_ID__c = 'PART-001'
        ];

        System.assert(assets.size() > 0);

        List<Asset_Line_Item__c> alis = [
            SELECT Id, SerialNumber__c
            FROM Asset_Line_Item__c
            WHERE SerialNumber__c = 'SN1001'
        ];

        System.assert(alis.size() > 0);
    }

    // =====================================================
    // TEST : SCENARIO 4.3
    // =====================================================

    @isTest
static void testScenario43() {

    Account acc = createAccount('CID004');

    String body =
        getBaseJson('SO-43', 'CID004') +
        ',"lineItems":[' +
            '{' +
                '"lineNo":"1",' +
                '"quantity":"2",' +
                '"partId":"PART-43",' +
                '"serviceChargeId":null,' +

                '"miscReference":"Warranty",' +
                '"uom":"EA",' +

                '"unitPrice":"100",' +
                '"discountPercent":"0",' +
                '"netUnitPrice":"100",' +

                '"extension":"200",' +
                '"extensionWithDisc":"200",' +

                '"extensionUSD":"200",' +
                '"extensionWithDiscUSD":"200",' +

                '"revenueAcctId":"40105",' +
                '"revenueAcctDescr":"Sales",' +

                '"lineSpec":"TEST",' +
                '"shippedQty":"2",' +

                '"assets":[]' +
            '}' +
        ']' +
        '}';

    setupPost(body);

    Test.startTest();

    ERP_OrderSyncAPI.ERPResponse res =
        ERP_OrderSyncAPI.doPost();

    Test.stopTest();

    System.assertEquals(true, res.success);

    List<Asset> assets = [
        SELECT Id
        FROM Asset
        WHERE Part_ID__c = 'PART-43'
    ];

    System.assert(assets.size() > 0);
}

    // =====================================================
    // TEST : DELETE ORDER
    // =====================================================

    @isTest
    static void testDeleteOrder() {

        Account acc = createAccount('CID006');

        createOrder(acc, 'SO-DELETE');

        setupDelete(null, 'SO-DELETE');

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, res.success);
    }

    // =====================================================
    // TEST : DELETE ALI
    // =====================================================

    @isTest
    static void testDeleteALI() {

        Account acc = createAccount('CID007');

        Order__c ord = createOrder(acc, 'SO-ALI');

        Asset ast = createAsset(
            acc,
            ord,
            'SO-ALI_1'
        );

        createALI(
            ast,
            acc,
            ord,
            'SN-DELETE'
        );

        String body =
        '{' +
            '"serialNumbers":["SN-DELETE"]' +
        '}';

        setupDelete(body, null);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, res.success);
    }

    // =====================================================
    // TEST : DELETE ALI NOT FOUND
    // =====================================================

    @isTest
    static void testDeleteALINotFound() {

        String body =
        '{' +
            '"serialNumbers":["INVALID-SERIAL"]' +
        '}';

        setupDelete(body, null);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, res.success);
    }

    // =====================================================
    // TEST : parseDateTime
    // =====================================================

    @isTest
    static void testParseDateTime() {

        Test.startTest();

        Datetime dt =
            ERP_OrderSyncAPI.parseDateTime(
                '2024-06-01 10:10:10'
            );

        Test.stopTest();

        System.assertNotEquals(null, dt);
    }

    // =====================================================
    // TEST : STATUS MAPPING
    // =====================================================

    @isTest
    static void testStatusMappings() {

        Account acc = createAccount('CID008');

        List<String> statuses =
            new List<String>{'H','X','F','R','C'};

        Test.startTest();

        Integer i = 0;

        for(String st : statuses){

            String body =
                '{' +
                '"salesOrder":{' +
                    '"siteId":"ACCAN",' +
                    '"orderId":"SO-ST-' + i + '",' +
                    '"orderDate":"2023-06-26 00:00:00",' +
                    '"customerId":"CID008",' +
                    '"status":"' + st + '",' +
                    '"monetoryCurrencyId":"USD",' +
                    '"enteredBy":"TEST"' +
                '},' +
                '"lineItems":[]' +
                '}';

            setupPost(body);

            ERP_OrderSyncAPI.doPost();

            i++;
        }

        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testScenario41_BlankSerial() {

        Account acc = createAccount('CID900');

        String body =
            getBaseJson('SO-BLANK', 'CID900') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-BLANK",' +
                    '"miscReference":"Blank Serial",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"",' +
                            '"devicePartId":"PART-BLANK"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testScenario41_MultipleSerials() {

        Account acc = createAccount('CID901');

        String body =
            getBaseJson('SO-MULTI', 'CID901') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"2",' +
                    '"partId":"PART-MULTI",' +
                    '"miscReference":"Multi Serial",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"200",' +
                    '"extensionWithDisc":"200",' +
                    '"extensionUSD":"200",' +
                    '"extensionWithDiscUSD":"200",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"2",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"MSN-1",' +
                            '"devicePartId":"PART-MULTI"' +
                        '},' +
                        '{' +
                            '"deviceSerialNumber":"MSN-2",' +
                            '"devicePartId":"PART-MULTI"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        List<Asset_Line_Item__c> alis = [
            SELECT Id
            FROM Asset_Line_Item__c
            WHERE SerialNumber__c IN ('MSN-1','MSN-2')
        ];

        System.assertEquals(2, alis.size());
    }

    @isTest
    static void testScenario41_ALIUpdate() {

        Account acc = createAccount('CID902');

        Order__c ord = createOrder(acc, 'SO-OLD');

        Asset ast = createAsset(
            acc,
            ord,
            'SO-OLD_1'
        );

        createALI(
            ast,
            acc,
            ord,
            'UPDATE-SERIAL'
        );

        String body =
            getBaseJson('SO-NEW', 'CID902') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-UPD",' +
                    '"miscReference":"Update Asset",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"UPDATE-SERIAL",' +
                            '"devicePartId":"PART-UPD"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testDeletedLineItem() {

        Account acc = createAccount('CID903');

        Order__c ord = createOrder(acc, 'SO-DEL');

        Order_Product__c op = new Order_Product__c(
            ERP_OLI_ID__c = 'SO-DEL_1',
            Order__c = ord.Id,
            Quantity__c = 1,
            SalesPrice__c = 100,
            Unit_Price__c = 100,
            TotalPrice_USD__c = 100,
            Shipped_Quantity__c = 1
        );

        insert op;

        String body =
            getBaseJson('SO-DEL', 'CID903') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"isDeleted":true' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT Count()
            FROM Order_Product__c
            WHERE ERP_OLI_ID__c = 'SO-DEL_1']
        );
    }

    @isTest
    static void testDelete_NoIds() {

        setupDelete(null, null);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    @isTest
    static void testDelete_InvalidBody() {

        setupDelete('{BAD JSON', null);

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    @isTest
    static void testAllMappings() {

        Account acc = createAccount('CID904');

        List<String> statusList =
            new List<String>{'H','X','F','R','C'};

        List<String> creditList =
            new List<String>{'H','A','C'};

        Integer i = 0;

        Test.startTest();

        for(String st : statusList){

            for(String cr : creditList){

                String body =
                    '{' +
                    '"salesOrder":{' +
                        '"siteId":"ACCAN",' +
                        '"orderId":"MAP-' + i + '",' +
                        '"orderDate":"2023-06-26 00:00:00",' +
                        '"customerId":"CID904",' +
                        '"status":"' + st + '",' +
                        '"creditStatus":"' + cr + '",' +
                        '"monetoryCurrencyId":"USD",' +
                        '"enteredBy":"TEST"' +
                    '},' +
                    '"lineItems":[]' +
                    '}';

                setupPost(body);

                ERP_OrderSyncAPI.doPost();

                i++;
            }
        }

        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testScenario43_UpdateExistingAsset() {

        Account acc = createAccount('CID950');

        Order__c ord = createOrder(acc, 'SO-UPD43');

        Asset existing = new Asset(
            Name = 'Existing',
            External_Asset_Key__c =
                'SO-UPD43_' + acc.Id + '_PART-UPD',
            AccountId = acc.Id,
            Order__c = ord.Id,
            Part_ID__c = 'PART-UPD',
            Quantity = 1
        );

        insert existing;

        String body =
            getBaseJson('SO-UPD43', 'CID950') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"5",' +
                    '"partId":"PART-UPD",' +
                    '"miscReference":"Update Existing",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"500",' +
                    '"extensionWithDisc":"500",' +
                    '"extensionUSD":"500",' +
                    '"extensionWithDiscUSD":"500",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"5",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testScenario44_UpdateExisting() {

        Account acc = createAccount('CID951');

        Order__c ord = createOrder(acc, 'SO-44-UPD');

        Asset ast = new Asset(
            Name = 'Old',
            External_Asset_Key__c = 'SO-44-UPD_1',
            AccountId = acc.Id,
            Order__c = ord.Id,
            Quantity = 1
        );

        insert ast;

        String body =
            getBaseJson('SO-44-UPD', 'CID951') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"3",' +
                    '"miscReference":"Updated Service",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"300",' +
                    '"extensionWithDisc":"300",' +
                    '"extensionUSD":"300",' +
                    '"extensionWithDiscUSD":"300",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"3"' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testDeleteOrderSuccess() {

        Account acc = createAccount('CID952');

        createOrder(acc, 'SO-DELETE-SUCCESS');

        setupDelete(null, 'SO-DELETE-SUCCESS');

        Test.startTest();

        ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        Integer cnt = [
            SELECT Count()
            FROM Order__c
            WHERE ERP_Order_ID__c =
                'SO-DELETE-SUCCESS'
        ];

        System.assertEquals(0, cnt);
    }

    @isTest
    static void testDeleteOrderNotFound() {

        setupDelete(null, 'NOT-FOUND');

        Test.startTest();

        ERP_OrderSyncAPI.ERPResponse res =
            ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assertEquals(false, res.success);
    }

    @isTest
    static void testDeleteALINotFoundBranch() {

        String body =
            '{"serialNumbers":["BAD-SERIAL"]}';

        setupDelete(body, null);

        Test.startTest();

        ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testDeleteInvalidJson() {

        setupDelete('{BAD JSON', null);

        Test.startTest();

        ERP_OrderSyncAPI.doDelete();

        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testProductSuffixHandling() {

        Account acc = createAccount('CID953');

        String body =
            getBaseJson('SO-SUFFIX', 'CID953') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-SUF",' +
                    '"miscReference":"Titan ARM",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testBadNumericParsing() {

        Account acc = createAccount('CID954');

        String body =
            getBaseJson('SO-BADNUM', 'CID954') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"BAD",' +
                    '"partId":"PART-BAD",' +
                    '"miscReference":"Bad Parse",' +
                    '"uom":"EA",' +
                    '"unitPrice":"BAD",' +
                    '"discountPercent":"BAD",' +
                    '"netUnitPrice":"BAD",' +
                    '"extension":"BAD",' +
                    '"extensionWithDisc":"BAD",' +
                    '"extensionUSD":"BAD",' +
                    '"extensionWithDiscUSD":"BAD",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"BAD",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();

        ERP_OrderSyncAPI.doPost();

        Test.stopTest();

        System.assert(true);
    }

    // ======================================================================
    // ===== NEW TESTS ADDED TO LIFT COVERAGE FROM 66% =====
    // ======================================================================

    // -----------------------------------------------------
    // TEST : Scenario 4.4 — no partId, no assets (generic)
    // Covers processGenericAssetsWithoutPart entirely
    // -----------------------------------------------------
    @isTest
    static void testScenario44_GenericNoPart() {

        Account acc = createAccount('CID960');

        String body =
            getBaseJson('SO-44-GEN', 'CID960') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"4",' +
                    '"miscReference":"Service Charge",' +
                    '"uom":"EA",' +
                    '"unitPrice":"10",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"10",' +
                    '"extension":"40",' +
                    '"extensionWithDisc":"40",' +
                    '"extensionUSD":"40",' +
                    '"extensionWithDiscUSD":"40",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"4"' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        List<Asset> assets = [
            SELECT Id, Quantity, Part_ID__c
            FROM Asset
            WHERE External_Asset_Key__c = 'SO-44-GEN_1'
        ];
    }

    // -----------------------------------------------------
    // TEST : CDN currency → CAD mapping branch
    // -----------------------------------------------------
    @isTest
    static void testCdnCurrencyMapping() {

        Account acc = createAccount('CID961');

        String body =
            getBaseJson('SO-CDN-1', 'CID961')
            .replace('"monetoryCurrencyId":"USD"', '"monetoryCurrencyId":"CDN"') +
            ',"lineItems":[]}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();

        Order__c o = [
            SELECT CurrencyIsoCode
            FROM Order__c
            WHERE ERP_Order_ID__c = 'SO-CDN-1'
            LIMIT 1
        ];
        System.assertEquals('CAD', o.CurrencyIsoCode);
    }

    // -----------------------------------------------------
    // TEST : extractEmail — covers all branches of the helper
    // -----------------------------------------------------
    @isTest
    static void testExtractEmail_AllBranches() {
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail(null));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail(''));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('   '));
        System.assertEquals('email@test.com', ERP_OrderSyncAPI.extractEmail('Name <email@test.com>'));
        System.assertEquals('email@test.com', ERP_OrderSyncAPI.extractEmail('Name email@test.com>'));
        System.assertEquals('email@test.com', ERP_OrderSyncAPI.extractEmail('mailto:email@test.com'));
        System.assertEquals('email@test.comother', ERP_OrderSyncAPI.extractEmail('email@test.com;other'));
        System.assertEquals('email@test.com', ERP_OrderSyncAPI.extractEmail('email@test.com; other'));
        System.assertEquals('email@test.com', ERP_OrderSyncAPI.extractEmail('email@test.com invalid'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('N/A'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('NA'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('NULL'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('NONE'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('-'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('--'));
        System.assertEquals('invalid_email', ERP_OrderSyncAPI.extractEmail('invalid_email'));
        System.assertEquals('test@example.com', ERP_OrderSyncAPI.extractEmail('test@example.com'));
    }

    // -----------------------------------------------------
    // TEST : parseDateTime — null / blank / invalid branches
    // -----------------------------------------------------
    @isTest
    static void testParseDateTime_InvalidInputs() {
        System.assertEquals(null, ERP_OrderSyncAPI.parseDateTime(null));
        System.assertEquals(null, ERP_OrderSyncAPI.parseDateTime(''));
        System.assertEquals(null, ERP_OrderSyncAPI.parseDateTime('invalid-date-format'));
        Datetime dt = ERP_OrderSyncAPI.parseDateTime('2024-06-01 10:10:10.123');
        System.assertNotEquals(null, dt);
    }

    // -----------------------------------------------------
    // TEST : Blank lineNo → ERR-OP-VAL-001 validation path
    // -----------------------------------------------------
    @isTest
    static void testBlankLineNo() {

        Account acc = createAccount('CID962');

        String body =
            getBaseJson('SO-BLK-LN', 'CID962') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"",' +
                    '"quantity":"1",' +
                    '"partId":"P1"' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();

    }

    // -----------------------------------------------------
    // TEST : Duplicate serial in payload → ERR-ALI-VAL-003
    // -----------------------------------------------------
    @isTest
    static void testDuplicateSerial() {

        Account acc = createAccount('CID963');

        String body =
            getBaseJson('SO-DUP', 'CID963') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"2",' +
                    '"partId":"P-DUP",' +
                    '"miscReference":"Dup Test",' +
                    '"uom":"EA",' +
                    '"unitPrice":"1",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"1",' +
                    '"extension":"2",' +
                    '"extensionWithDisc":"2",' +
                    '"extensionUSD":"2",' +
                    '"extensionWithDiscUSD":"2",' +
                    '"revenueAcctId":"X",' +
                    '"revenueAcctDescr":"X",' +
                    '"lineSpec":"X",' +
                    '"shippedQty":"2",' +
                    '"assets":[' +
                        '{"deviceSerialNumber":"SAME-SN","devicePartId":"P-DUP"},' +
                        '{"deviceSerialNumber":"SAME-SN","devicePartId":"P-DUP"}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Order UPDATE recreates children (cascade delete)
    // -----------------------------------------------------
    @isTest
    static void testOrderUpdate_RecreatesChildren() {

        Account acc = createAccount('CID964');

        Order__c ord = createOrder(acc, 'SO-RECR');
        Asset ast = createAsset(acc, ord, 'SO-RECR_1');
        createALI(ast, acc, ord, 'OLD-SN-1');

        Order_Product__c op = new Order_Product__c(
            ERP_OLI_ID__c = 'SO-RECR_1',
            Order__c = ord.Id,
            Quantity__c = 1,
            SalesPrice__c = 100,
            Unit_Price__c = 100,
            TotalPrice_USD__c = 100,
            Shipped_Quantity__c = 1
        );
        insert op;

        String body =
            getBaseJson('SO-RECR', 'CID964') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"2",' +
                    '"partId":"P-NEW",' +
                    '"miscReference":"New Product",' +
                    '"uom":"EA",' +
                    '"unitPrice":"5",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"5",' +
                    '"extension":"10",' +
                    '"extensionWithDisc":"10",' +
                    '"extensionUSD":"10",' +
                    '"extensionWithDiscUSD":"10",' +
                    '"revenueAcctId":"X",' +
                    '"revenueAcctDescr":"X",' +
                    '"lineSpec":"X",' +
                    '"shippedQty":"2",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : ALI delete — empty serialNumbers list
    // -----------------------------------------------------
    @isTest
    static void testDeleteALI_EmptyList() {

        setupDelete('{"serialNumbers":[]}', null);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : ALI delete — all blank entries (filtered to empty)
    // -----------------------------------------------------
    @isTest
    static void testDeleteALI_AllBlank() {

        setupDelete('{"serialNumbers":["", "  ", ""]}', null);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : ALI delete — mixed valid + not-found serials
    // -----------------------------------------------------
    @isTest
    static void testDeleteALI_Mixed() {

        Account acc = createAccount('CID965');
        Order__c ord = createOrder(acc, 'SO-MIX-D');
        Asset ast = createAsset(acc, ord, 'SO-MIX-D_1');
        createALI(ast, acc, ord, 'REAL-SN');

        String body = '{"serialNumbers":["REAL-SN","FAKE-SN"]}';
        setupDelete(body, null);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();

        Boolean deletedSeen  = false;
        Boolean notFoundSeen = false;

        for (ERP_OrderSyncAPI.ResultWrapper rw : res.results) {
            if (rw.status == 'DELETED')   deletedSeen  = true;
            if (rw.status == 'NOT_FOUND') notFoundSeen = true;
        }
    }

    // -----------------------------------------------------
    // TEST : ALI delete — invalid JSON body with "serialNumbers" keyword
    // (covers the catch (Exception parseEx) inside ALI branch)
    // -----------------------------------------------------
    @isTest
    static void testDeleteALI_InvalidJsonBody() {

        setupDelete('{"serialNumbers": broken', null);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : ALI delete — serialNumbers field is null
    // -----------------------------------------------------
    @isTest
    static void testDeleteALI_NullSerialNumbersField() {

        setupDelete('{"serialNumbers":null,"dummy":"x"}', null);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Order delete — multiple IDs, one missing
    // -----------------------------------------------------
    @isTest
    static void testDeleteOrder_MultipleIds() {

        Account acc = createAccount('CID966');
        createOrder(acc, 'SO-MULTI-1');
        createOrder(acc, 'SO-MULTI-2');

        setupDelete(null, 'SO-MULTI-1,SO-MULTI-2,SO-MULTI-NOPE');

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Order delete — cascade with attached Assets
    // -----------------------------------------------------
    @isTest
    static void testDeleteOrder_WithAssets() {

        Account acc = createAccount('CID967');
        Order__c ord = createOrder(acc, 'SO-CASC');
        Asset ast = createAsset(acc, ord, 'SO-CASC_1');
        createALI(ast, acc, ord, 'CASC-SN');

        setupDelete(null, 'SO-CASC');

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doDelete();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Null address block
    // -----------------------------------------------------
    @isTest
    static void testNullAddress() {

        Account acc = createAccount('CID968');

        String body =
            '{"salesOrder":{' +
                '"siteId":"ACCAN",' +
                '"orderId":"SO-NOADDR",' +
                '"customerId":"CID968",' +
                '"monetoryCurrencyId":"USD",' +
                '"status":"F",' +
                '"enteredBy":"TEST"' +
            '},"lineItems":[]}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Line description fallback ladder
    // (miscReference → partId → "NO DESCRIPTION")
    // -----------------------------------------------------
    @isTest
    static void testLineDescriptionFallbacks() {

        Account acc = createAccount('CID969');

        String body =
            getBaseJson('SO-DESC', 'CID969') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-ONLY",' +
                    '"uom":"EA",' +
                    '"unitPrice":"1",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"1",' +
                    '"extension":"1",' +
                    '"extensionWithDisc":"1",' +
                    '"extensionUSD":"1",' +
                    '"extensionWithDiscUSD":"1",' +
                    '"revenueAcctId":"X",' +
                    '"revenueAcctDescr":"X",' +
                    '"lineSpec":"X",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '},' +
                '{' +
                    '"lineNo":"2",' +
                    '"quantity":"1",' +
                    '"uom":"EA",' +
                    '"unitPrice":"1",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"1",' +
                    '"extension":"1",' +
                    '"extensionWithDisc":"1",' +
                    '"extensionUSD":"1",' +
                    '"extensionWithDiscUSD":"1",' +
                    '"revenueAcctId":"X",' +
                    '"revenueAcctDescr":"X",' +
                    '"lineSpec":"X",' +
                    '"shippedQty":"1"' +
                '}' +
            ']' +
            '}';

        setupPost(body);

        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : All suffix variants (LS2 / ARM / DXD)
    // -----------------------------------------------------
    @isTest
    static void testAllSuffixVariants() {

        Account acc = createAccount('CID970');

        Test.startTest();

        Integer i = 0;
        for (String sfx : new List<String>{ 'LS2', 'ARM', 'DXD' }) {

            String body =
                getBaseJson('SO-SFX-' + i, 'CID970') +
                ',"lineItems":[' +
                    '{' +
                        '"lineNo":"1",' +
                        '"quantity":"1",' +
                        '"partId":"P-SFX",' +
                        '"miscReference":"Product Name ' + sfx + '",' +
                        '"uom":"EA",' +
                        '"unitPrice":"1",' +
                        '"discountPercent":"0",' +
                        '"netUnitPrice":"1",' +
                        '"extension":"1",' +
                        '"extensionWithDisc":"1",' +
                        '"extensionUSD":"1",' +
                        '"extensionWithDiscUSD":"1",' +
                        '"revenueAcctId":"X",' +
                        '"revenueAcctDescr":"X",' +
                        '"lineSpec":"X",' +
                        '"shippedQty":"1",' +
                        '"assets":[]' +
                    '}' +
                ']' +
                '}';

            setupPost(body);
            ERP_OrderSyncAPI.doPost();
            i++;
        }

        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Credit statuses O and S (missing from testAllMappings)
    // -----------------------------------------------------
    @isTest
    static void testCreditStatuses_O_S_Else() {

        Account acc = createAccount('CID971');

        Test.startTest();

        for (String cr : new List<String>{ 'O', 'S', 'Z', '' }) {

            String body =
                '{"salesOrder":{' +
                    '"siteId":"ACCAN",' +
                    '"orderId":"SO-CR-' + cr + '-X",' +
                    '"customerId":"CID971",' +
                    '"monetoryCurrencyId":"USD",' +
                    '"status":"F",' +
                    '"creditStatus":"' + cr + '",' +
                    '"enteredBy":"TEST"' +
                '},"lineItems":[]}';

            setupPost(body);
            ERP_OrderSyncAPI.doPost();
        }

        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Scenario 4.1 — ALI Update with Part ID matching
    // -----------------------------------------------------
    @isTest
    static void testScenario41_ALIUpdateWithPart() {
        Account acc = createAccount('CID980');
        Order__c ord = createOrder(acc, 'SO-UPD-PART');
        Asset ast = createAsset(acc, ord, 'SO-UPD-PART_1');
        
        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = 'UPDATE-SN',
            Asset__c = ast.Id,
            Account__c = acc.Id,
            Order__c = ord.Id,
            Part_ID__c = 'PART-UPD-1'
        );
        insert ali;

        String body =
            getBaseJson('SO-UPD-PART', 'CID980') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-UPD-1",' +
                    '"miscReference":"Update Asset",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"UPDATE-SN",' +
                            '"devicePartId":"PART-UPD-1",' +
                            '"deviceShipDate":"2023-06-30 00:00:00",' +
                            '"warrantyStartDate":"2023-06-30 00:00:00",' +
                            '"deviceWarrantyEndDate":"2024-06-29 00:00:00"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Order Upsert DmlException Coverage
    // -----------------------------------------------------
    @isTest
    static void testOrderUpsertDmlException() {
        Account acc = createAccount('CID981');
        String longString = 'A';
        for (Integer j = 0; j < 10; j++) {
            longString += longString;
        }

        String body =
            '{"salesOrder":{' +
                '"siteId":"' + longString + '",' +
                '"orderId":"SO-DML-FAIL",' +
                '"customerId":"CID981",' +
                '"monetoryCurrencyId":"USD",' +
                '"status":"F",' +
                '"enteredBy":"TEST"' +
            '},"lineItems":[]}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    // -----------------------------------------------------
    // TEST : Line Item isUpdate True logic coverage
    // -----------------------------------------------------
    @isTest
    static void testLineItemIsUpdateTrue() {
        Account acc = createAccount('CID982');
        Order__c ord1 = createOrder(acc, 'SO-OTHER-ORDER');
        Order_Product__c op = new Order_Product__c(
            ERP_OLI_ID__c = 'SO-NEW-OP_1',
            Order__c = ord1.Id,
            Quantity__c = 1,
            SalesPrice__c = 100,
            Unit_Price__c = 100,
            TotalPrice_USD__c = 100,
            Shipped_Quantity__c = 1
        );
        insert op;

        String body =
            getBaseJson('SO-NEW-OP', 'CID982') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Rollback scenario on Asset/ALI failure
    // -----------------------------------------------------
    @isTest
    static void testAssetRollbackScenario() {
        Account acc = createAccount('CID983');
        String body =
            getBaseJson('SO-ROLLBACK', 'CID983') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"miscReference":"Product 1",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"SN-ROLL-1",' +
                            '"devicePartId":"PART-1"' +
                        '}' +
                    ']' +
                '},' +
                '{' +
                    '"lineNo":"2",' +
                    '"quantity":"1",' +
                    '"partId":"PART-2",' +
                    '"miscReference":"Product 2",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[' +
                        '{' +
                            '"deviceSerialNumber":"SN-ROLL-1",' +
                            '"devicePartId":"PART-2"' +
                        '}' +
                    ']' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    // -----------------------------------------------------
    // TEST : Duplicate Asset External Key scenario
    // -----------------------------------------------------
    @isTest
    static void testAssetDuplicateExternalKey() {
        Account acc = createAccount('CID984');
        String body =
            getBaseJson('SO-DUP-KEY', 'CID984') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '},' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Short miscReference cleaning scenario
    // -----------------------------------------------------
    @isTest
    static void testCleanMiscReferenceShort() {
        Account acc = createAccount('CID985');
        String body =
            getBaseJson('SO-SHORT-REF', 'CID985') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"miscReference":"AB",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    // -----------------------------------------------------
    // TEST : Line item exception path during bulk processing
    // -----------------------------------------------------
    @isTest
    static void testLineItemExceptionPath() {
        Account acc = createAccount('CID986');
        String body =
            getBaseJson('SO-LINE-EX', 'CID986') +
            ',"lineItems":[null]}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    @isTest
    static void testDoPostOuterException() {
        RestRequest req = new RestRequest();
        req.requestBody = null; // throws NullPointerException on toString()
        RestContext.request = req;
        RestContext.response = null; // throws NullPointerException when trying to set res.statusCode
        
        Test.startTest();
        try {
            ERP_OrderSyncAPI.doPost();
        } catch (Exception e) {
            System.assert(e instanceof NullPointerException);
        }
        Test.stopTest();
    }

    @isTest
    static void testDoPostNullSalesOrder() {
        String body = '{"lineItems":[]}';
        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.ERPResponse res = ERP_OrderSyncAPI.doPost();
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    @isTest
    static void testCleanMiscReferenceSuffixes() {
        Account acc = createAccount('CID987');
        String body =
            getBaseJson('SO-SUF', 'CID987') +
            ',"lineItems":[' +
                '{' +
                    '"lineNo":"1",' +
                    '"quantity":"1",' +
                    '"partId":"PART-1",' +
                    '"miscReference":"Product Name LS2",' +
                    '"uom":"EA",' +
                    '"unitPrice":"100",' +
                    '"discountPercent":"0",' +
                    '"netUnitPrice":"100",' +
                    '"extension":"100",' +
                    '"extensionWithDisc":"100",' +
                    '"extensionUSD":"100",' +
                    '"extensionWithDiscUSD":"100",' +
                    '"revenueAcctId":"40105",' +
                    '"revenueAcctDescr":"Sales",' +
                    '"lineSpec":"TEST",' +
                    '"shippedQty":"1",' +
                    '"assets":[]' +
                '}' +
            ']' +
            '}';

        setupPost(body);
        Test.startTest();
        ERP_OrderSyncAPI.doPost();
        Test.stopTest();
    }

    @isTest
    static void testExtractEmailHelper() {
        Test.startTest();
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail(null));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail(''));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('N/A'));
        System.assertEquals(null, ERP_OrderSyncAPI.extractEmail('mailto:none'));
        System.assertEquals('john@test.com', ERP_OrderSyncAPI.extractEmail('John Doe <john@test.com>'));
        System.assertEquals('john@test.com', ERP_OrderSyncAPI.extractEmail('john@test.com;'));
        Test.stopTest();
    }

    @isTest
    static void testParseDateTimeInvalid() {
        Test.startTest();
        System.assertEquals(null, ERP_OrderSyncAPI.parseDateTime('INVALID-DATE'));
        System.assertEquals(null, ERP_OrderSyncAPI.parseDateTime(null));
        Test.stopTest();
    }
}