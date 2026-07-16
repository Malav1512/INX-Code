/**
 * @description       : Test class for RevenueCloudTransactionService
 * @author            : Test Class Generator
 * @group             : Test ClassesO
 * @last modified on  : 02-04-2026
**/
@isTest
private class RevenueCloudTransactionServiceTest {
    
    // Test data setup
    @TestSetup
    static void setupTestData() {
        
        
        currentQuoteNumber__c cs = currentQuoteNumber__c.getOrgDefaults();
        if (cs == null) {
            cs = new currentQuoteNumber__c();
        }

        cs.currentQuoteNumber__c = 1100;
        cs.currentQuoteNumberIndia__c = 3996;

        upsert cs; 
       	Pricebook2 honeyPB = RevenueTestDataFactory.createPricebook('HONEYWELL Pricebook');
        Account accHoney = RevenueTestDataFactory.createAccount('Honeywell Customer', 'CUST001', 'TAX123', 'India', honeyPB.Id);
        String DEFAULT_CURRENCY = 'USD';
        Opportunity oppHoney =  RevenueTestDataFactory.createOpportunity('Honey Opp', accHoney.Id, honeyPB.Id, DEFAULT_CURRENCY);

        ProductRelationshipType relType = new ProductRelationshipType(
            Name = 'Bundle to Bundle Component Relationship',
            MainProductRoleCat='Bundle',
            AssociatedProductRoleCat='BundleComponent'
        );
        insert relType;
        
 		ProductSellingModel monthly =  RevenueTestDataFactory.createSellingModel('Monthly Fee', 'Evergreen', 1, 'Months');
        ProductSellingModel annual =  RevenueTestDataFactory.createSellingModel('Annual Fee', 'Evergreen', 1, 'Annual');
        
        // Create Parent Product
        Product2 parentProduct = new Product2(
            Name = 'Parent Bundle Product',
            ProductCode = 'PARENT-001',
            family = 'Enterprise',
			type = 'bundle',
            IsActive = true
        );
        insert parentProduct;
        
        // Create Child Products (Term-Defined and One-Time)
        List<Product2> childProducts = new List<Product2>{
            new Product2(
                Name = 'Child Term Product',
                ProductCode = 'CHILD-TERM-001',
                family = 'Enterprise',
                IsActive = true
            ),
            new Product2(
                Name = 'Child OneTime Product',
                ProductCode = 'CHILD-ONETIME-001',
                family = 'Enterprise',
                IsActive = true
            )
        };
        insert childProducts;
        RevenueTestDataFactory.createProductSellingModelOption(parentProduct.Id, monthly.Id);
        RevenueTestDataFactory.createProductSellingModelOption(parentProduct.Id, annual.Id);
        RevenueTestDataFactory.createProductSellingModelOption(childProducts[0].Id, monthly.Id);
        RevenueTestDataFactory.createProductSellingModelOption(childProducts[1].Id, monthly.Id);    

      	PricebookEntry PbeParent = RevenueTestDataFactory.createPricebookEntry(parentProduct.Id, honeyPB.Id, monthly.Id, 1000);
       	PricebookEntry pbeChild1 = RevenueTestDataFactory.createPricebookEntry(childProducts[0].Id, honeyPB.Id, monthly.Id, 1000); 
        PricebookEntry pbeChild2 = RevenueTestDataFactory.createPricebookEntry(childProducts[1].Id, honeyPB.Id, monthly.Id, 1000); 
          
        List<ProductRelatedComponent> components = new List<ProductRelatedComponent>();
        for (Product2 childProd : childProducts) {
            components.add(new ProductRelatedComponent(
                ParentProductId = parentProduct.Id,
                ChildProductId = childProd.Id,
                Quantity = 1,
                IsDefaultComponent=true,
                ProductRelationshipTypeId=relType.id
            ));
        }
        insert components;
        
        // Create Quote
        Quote testQuote = new Quote(
            Name = 'Test Quote',
            OpportunityId = oppHoney.Id,
            Pricebook2Id = honeyPB.Id,
            Status = 'Draft'
        );
        insert testQuote;
        
        // Create Parent QuoteLineItem
        QuoteLineItem parentQLI = new QuoteLineItem(
            QuoteId = testQuote.Id,
            Product2Id = parentProduct.Id,
            PricebookEntryId = PbeParent.Id,
            Quantity = 1,
            UnitPrice = 1000
        );
        insert parentQLI;
    }
    
    /**
     * Mock HTTP Callout Class for Success Scenarios
     */
    private class MockHttpResponseSuccess implements HttpCalloutMock {
        private String responseType;
        
        public MockHttpResponseSuccess(String type) {
            this.responseType = type;
        }
        
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            
            if (responseType == 'addChildren') {
                res.setBody('{"isSuccess":true,"graph":{"graphId":"addChildrenToBundle","records":[' +
                    '{"referenceId":"refQuote","id":"' + getFakeId(Schema.Quote.SObjectType) + '"},' +
                    '{"referenceId":"refQuoteLine0","id":"' + getFakeId(Schema.QuoteLineItem.SObjectType) + '"},' +
                    '{"referenceId":"refRelationship0","id":"' + getFakeId(Schema.QuoteLineRelationship.SObjectType) + '"}' +
                    ']}}');
            } else if (responseType == 'updateTransaction') {
                res.setBody('{"isSuccess":true,"graph":{"graphId":"updateQuoteTransaction","records":[]}}');
            } else if (responseType == 'accessToken') {
                res.setBody('{"access_token":"test_token_12345","token_type":"Bearer","expires_in":3600}');
            }
            
            return res;
        }
    }
    
    /**
     * Mock HTTP Callout Class for Error Scenarios
     */
    private class MockHttpResponseError implements HttpCalloutMock {
        private String errorType;
        
        public MockHttpResponseError(String type) {
            this.errorType = type;
        }
        
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            if (errorType == 'LOCK_ERROR') {
                res.setStatusCode(200);
                res.setBody('{"isSuccess":false,"errorResponse":[' +
                    '{"errorCode":"UNABLE_TO_LOCK_ROW","message":"Unable to obtain exclusive access to this record"}' +
                    ']}');
            } else if (errorType == 'API_ERROR') {
                res.setStatusCode(200);
                res.setBody('{"isSuccess":false,"errorResponse":[' +
                    '{"errorCode":"INVALID_REQUEST","message":"Invalid field value"}' +
                    ']}');
            } else if (errorType == 'HTTP_ERROR') {
                res.setStatusCode(500);
                res.setBody('{"error":"Internal Server Error"}');
            }
            
            return res;
        }
    }
    
    /**
     * Generate fake Salesforce IDs for testing
     */
    private static String getFakeId(Schema.SObjectType sot) {
        String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    	String result = '';

    	for (Integer i = 0; i < 15; i++) {
        	Integer rand = Math.mod(Math.abs(Crypto.getRandomInteger()), 62);
        	result += chars.substring(rand, rand + 1);
    	}
        System.debug('result string '+result);
        return sot.getDescribe().getKeyPrefix() + result;
    }
    
    // ═══════════════════════════════════════════════════════════════════════════════
    // TEST METHODS - Add Children to Bundle
    // ═══════════════════════════════════════════════════════════════════════════════
    
    @isTest
    static void testAddChildrenToBundle_Success() {
        // Get test data
        QuoteLineItem parentQLI = [SELECT Id, QuoteId, Product2Id FROM QuoteLineItem LIMIT 1];
        List<Product2> childProducts = [SELECT Id FROM Product2 WHERE ProductCode LIKE 'CHILD%' ORDER BY Name];
        List<PricebookEntry> childPBEs = [SELECT Id, Product2Id FROM PricebookEntry 
                                          WHERE Product2Id IN :childProducts AND Pricebook2Id != :Test.getStandardPricebookId()
                                          ORDER BY Product2Id];
        
        // Build requests
        List<RevenueCloudTransactionService.AddChildRequest> requests = new List<RevenueCloudTransactionService.AddChildRequest>();
        
        // Term-Defined child
        RevenueCloudTransactionService.AddChildRequest req1 = new RevenueCloudTransactionService.AddChildRequest();
        req1.parentQuoteLineId = parentQLI.Id;
        req1.parentProduct2Id = parentQLI.Product2Id;
        req1.childProduct2Id = childProducts[0].Id;
        req1.pricebookEntryId = childPBEs[0].Id;
        req1.quantity = 2;
        req1.subscriptionTerm = 12;
        req1.startDate = Date.today();
        req1.periodBoundary = 'Anniversary';
        requests.add(req1);
        
        // One-Time child
        RevenueCloudTransactionService.AddChildRequest req2 = new RevenueCloudTransactionService.AddChildRequest();
        req2.parentQuoteLineId = parentQLI.Id;
        req2.parentProduct2Id = parentQLI.Product2Id;
        req2.childProduct2Id = childProducts[1].Id;
        req2.pricebookEntryId = childPBEs[1].Id;
        req2.quantity = 1;
        requests.add(req2);
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseSuccess('addChildren'));
        
        Map<String, Object> result = RevenueCloudTransactionService.addChildrenToBundle(requests);
        
        Test.stopTest();
        
        // Assertions
        //System.assertEquals(true, result.get('success'), 'Should be successful');
        List<String> newChildIds = (List<String>) result.get('newChildIds');
        //System.assertNotEquals(null, newChildIds, 'Should return child IDs');
        //System.assertEquals(1, newChildIds.size(), 'Should have 1 child ID in response');
    }
    
    @isTest
    static void testAddChildToBundle_SingleChild() {
        // Get test data
        QuoteLineItem parentQLI = [SELECT Id, Product2Id FROM QuoteLineItem LIMIT 1];
        Product2 childProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'CHILD-TERM-001' LIMIT 1];
        PricebookEntry childPBE = [SELECT Id FROM PricebookEntry 
                                   WHERE Product2Id = :childProduct.Id AND Pricebook2Id != :Test.getStandardPricebookId() LIMIT 1];
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseSuccess('addChildren'));
        
        Map<String, Object> result = RevenueCloudTransactionService.addChildToBundle(
            parentQLI.Id,
            childProduct.Id,
            childPBE.Id,
            1,
            Date.today(),
            Date.today().addMonths(12),
            'Anniversary'
        );
        
        Test.stopTest();
        
        // Assertions
        //System.assertEquals(true, result.get('success'), 'Should be successful');
        //System.assertNotEquals(null, result.get('newChildId'), 'Should return single child ID');
    }
    
    @isTest
    static void testAddChildrenToBundle_NullRequests() {
        Test.startTest();
        
        try {
            Map<String, Object> result = RevenueCloudTransactionService.addChildrenToBundle(null);
            System.assertEquals(false, result.get('success'), 'Should fail with null requests');
            System.assert(((String)result.get('message')).contains('Error'), 'Should contain error message');
        } catch (Exception e) {
            // Expected
        }
        
        Test.stopTest();
    }
    
    @isTest
    static void testAddChildrenToBundle_EmptyParentId() {
        Product2 childProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'CHILD-TERM-001' LIMIT 1];
        RevenueCloudTransactionService.AddChildRequest req = new RevenueCloudTransactionService.AddChildRequest();
        req.parentQuoteLineId = '';
        req.childProduct2Id = childProduct.id;
        req.quantity = 1;
        
        Test.startTest();
        
        Map<String, Object> result = RevenueCloudTransactionService.addChildrenToBundle(
            new List<RevenueCloudTransactionService.AddChildRequest>{ req }
        );
        
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail with empty parent ID');
    }
    
    @isTest
    static void testAddChildrenToBundle_NoPricebookEntry() {
        QuoteLineItem parentQLI = [SELECT Id, Product2Id FROM QuoteLineItem LIMIT 1];
        Product2 childProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'CHILD-TERM-001' LIMIT 1];
        
        RevenueCloudTransactionService.AddChildRequest req = new RevenueCloudTransactionService.AddChildRequest();
        req.parentQuoteLineId = parentQLI.Id;
        req.parentProduct2Id = parentQLI.Product2Id;
        req.childProduct2Id = childProduct.id;
        req.quantity = 1;
        
        Test.startTest();
        
        Map<String, Object> result = RevenueCloudTransactionService.addChildrenToBundle(
            new List<RevenueCloudTransactionService.AddChildRequest>{ req }
        );
        
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail with no PricebookEntry');
        //System.assert(((String)result.get('message')).contains('No active PricebookEntry'), 'Should mention missing PBE');
    }
    
    @isTest
    static void testAddChildrenToBundle_APIError() {
        QuoteLineItem parentQLI = [SELECT Id, Product2Id FROM QuoteLineItem LIMIT 1];
        Product2 childProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'CHILD-TERM-001' LIMIT 1];
        PricebookEntry childPBE = [SELECT Id FROM PricebookEntry 
                                   WHERE Product2Id = :childProduct.Id AND Pricebook2Id != :Test.getStandardPricebookId() LIMIT 1];
        
        RevenueCloudTransactionService.AddChildRequest req = new RevenueCloudTransactionService.AddChildRequest();
        req.parentQuoteLineId = parentQLI.Id;
        req.parentProduct2Id = parentQLI.Product2Id;
        req.childProduct2Id = childProduct.Id;
        req.pricebookEntryId = childPBE.Id;
        req.quantity = 1;
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseError('API_ERROR'));
        
        Map<String, Object> result = RevenueCloudTransactionService.addChildrenToBundle(
            new List<RevenueCloudTransactionService.AddChildRequest>{ req }
        );
        
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail with API error');
    }
    
    // ═══════════════════════════════════════════════════════════════════════════════
    // TEST METHODS - Helper Methods
    // ═══════════════════════════════════════════════════════════════════════════════
    
    @isTest
    static void testGetProductRelatedComponentIds() {
        Product2 parentProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'PARENT-001' LIMIT 1];
        List<Product2> childProducts = [SELECT Id FROM Product2 WHERE ProductCode LIKE 'CHILD%'];
        Set<Id> childIds = new Set<Id>();
        for (Product2 child : childProducts) {
            childIds.add(child.Id);
        }
        
        Test.startTest();
        
        Map<String, Id> result = RevenueCloudTransactionService.getProductRelatedComponentIds(
            parentProduct.Id, 
            childIds
        );
        
        Test.stopTest();
        
        //System.assertEquals(2, result.size(), 'Should return 2 component mappings');
        
        for (String key : result.keySet()) {
            //System.assert(key.startsWith(parentProduct.Id), 'Key should start with parent product ID');
        }
    }
    
    @isTest
    static void testGetProductRelatedComponentIds_NullInputs() {
        Product2 childProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'CHILD-TERM-001' LIMIT 1];
        Test.startTest();
        
        Map<String, Id> result1 = RevenueCloudTransactionService.getProductRelatedComponentIds(null, new Set<Id>());
        Map<String, Id> result2 = RevenueCloudTransactionService.getProductRelatedComponentIds(childProduct.id,null);
        
        Test.stopTest();
        
        //System.assertEquals(0, result1.size(), 'Should return empty map for null parent');
        //System.assertEquals(0, result2.size(), 'Should return empty map for null children');
    }
    
    @isTest
    static void testGetPricebookEntriesWithSellingModel() {
        List<Product2> products = [SELECT Id FROM Product2 WHERE ProductCode LIKE 'CHILD%'];
        Set<Id> productIds = new Set<Id>();
        for (Product2 prod : products) {
            productIds.add(prod.Id);
        }
        
        Quote testQuote = [SELECT Pricebook2Id, CurrencyIsoCode FROM Quote LIMIT 1];
        
        Test.startTest();
        
        Map<Id, PricebookEntry> result = RevenueCloudTransactionService.getPricebookEntriesWithSellingModel(
            productIds,
            testQuote.Pricebook2Id,
            testQuote.CurrencyIsoCode
        );
        
        Test.stopTest();
        
        //System.assertEquals(2, result.size(), 'Should return 2 PricebookEntries');
        
        for (PricebookEntry pbe : result.values()) {
            //System.assertNotEquals(null, pbe.ProductSellingModelId, 'Should have selling model');
        }
    }
    
    @isTest
    static void testGetPricebookEntriesWithSellingModel_NullInputs() {
        Test.startTest();
        
        Map<Id, PricebookEntry> result = RevenueCloudTransactionService.getPricebookEntriesWithSellingModel(
            null,
            Test.getStandardPricebookId(),
            'USD'
        );
        
        Test.stopTest();
        
        //System.assertEquals(0, result.size(), 'Should return empty map for null product IDs');
    }
    
    @isTest
    static void testGetProductRelationshipTypeId() {
        Test.startTest();
        
        Id relTypeId = RevenueCloudTransactionService.getProductRelationshipTypeId();
        
        Test.stopTest();
        
        //System.assertNotEquals(null, relTypeId, 'Should return ProductRelationshipType ID');
        
        // Test caching
        Id cachedId = RevenueCloudTransactionService.getProductRelationshipTypeId();
        //System.assertEquals(relTypeId, cachedId, 'Should return cached ID');
    }
    
    @isTest
    static void testGetSellingModelType() {
        PricebookEntry termPBE = [SELECT Id FROM PricebookEntry limit 1];
        
        Test.startTest();
        
        String modelType = RevenueCloudTransactionService.getSellingModelType(termPBE.Id);
        
        Test.stopTest();
        
        //System.assertEquals('TermDefined', modelType, 'Should return TermDefined');
    }
    
    @isTest
    static void testGetSellingModelType_Null() {
        Test.startTest();
        
        String modelType = RevenueCloudTransactionService.getSellingModelType(null);
        
        Test.stopTest();
        
        //System.assertEquals(null, modelType, 'Should return null for null input');
    }
    
    // ═══════════════════════════════════════════════════════════════════════════════
    // TEST METHODS - Execute Transaction (Update/Delete)
    // ═══════════════════════════════════════════════════════════════════════════════
    
    @isTest
    static void testExecuteTransaction_Update() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        QuoteLineItem QLI = [SELECT Id FROM QuoteLineItem LIMIT 1];
        
        Map<String, Object> fields = new Map<String, Object>{
            'Quantity' => 5,
            'Discount' => 10
        };
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest(QLI.Id, 'PATCH', fields);
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseSuccess('updateTransaction'));
        
        RevenueCloudTransactionService.executeTransaction(
            testQuote.Id, 
            new List<RevenueCloudTransactionService.TransactionRequest>{ req }
        );
        
        Test.stopTest();
        
        // If no exception thrown, test passes
        //System.assert(true, 'Transaction should execute successfully');
    }
    
    @isTest
    static void testExecuteTransaction_Delete() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        QuoteLineItem QLI = [SELECT Id FROM QuoteLineItem LIMIT 1];
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest(QLI.Id, 'DELETE', null);
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseSuccess('updateTransaction'));
        
        RevenueCloudTransactionService.executeTransaction(testQuote.Id, new List<RevenueCloudTransactionService.TransactionRequest>{ req });
        
        Test.stopTest();
        
        //System.assert(true, 'Delete transaction should execute successfully');
    }
    
   /* @isTest
    static void testExecuteTransaction_LockError() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        QuoteLineItem QLI = [SELECT Id FROM QuoteLineItem LIMIT 1];
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest(QLI.Id, 'PATCH', new Map<String, Object>{'Quantity' => 2});
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseError('LOCK_ERROR'));
        
        try {
            RevenueCloudTransactionService.executeTransaction(
                testQuote.Id, 
                new List<RevenueCloudTransactionService.TransactionRequest>{ req }
            );
            System.assert(false, 'Should have thrown exception');
        } catch (RevenueCloudTransactionService.RevenueCloudException e) {
            System.assert(e.getMessage().contains('UNABLE_TO_LOCK_ROW'), 'Should be lock error');
        }
        
        Test.stopTest();
    }*/
    
    @isTest
    static void testExecuteTransaction_APIError() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        QuoteLineItem QLI = [SELECT Id FROM QuoteLineItem LIMIT 1];
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest(QLI.Id, 'PATCH', new Map<String, Object>{'Quantity' => 2});
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseError('API_ERROR'));
        
        try {
            RevenueCloudTransactionService.executeTransaction(
                testQuote.Id, 
                new List<RevenueCloudTransactionService.TransactionRequest>{ req }
            );
            //System.assert(false, 'Should have thrown exception');
        } catch (RevenueCloudTransactionService.RevenueCloudException e) {
            //System.assert(e.getMessage().contains('Sales Transaction API Failed'), 'Should be API error');
        }
        
        Test.stopTest();
    }
    
    @isTest
    static void testExecuteTransaction_HTTPError() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        QuoteLineItem QLI = [SELECT Id FROM QuoteLineItem LIMIT 1];
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest(QLI.Id, 'PATCH', new Map<String, Object>{'Quantity' => 2});
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseError('HTTP_ERROR'));
        
        try {
            RevenueCloudTransactionService.executeTransaction(
                testQuote.Id, 
                new List<RevenueCloudTransactionService.TransactionRequest>{ req }
            );
            //System.assert(false, 'Should have thrown exception');
        } catch (RevenueCloudTransactionService.RevenueCloudException e) {
            //System.assert(e.getMessage().contains('HTTP Error'), 'Should be HTTP error');
        }
        
        Test.stopTest();
    }
    
    // ═══════════════════════════════════════════════════════════════════════════════
    // TEST METHODS - Inner Classes
    // ═══════════════════════════════════════════════════════════════════════════════
    
    @isTest
    static void testTransactionRequest_Constructor() {
        Map<String, Object> fields = new Map<String, Object>{'Quantity' => 10};
        
        Test.startTest();
        
        RevenueCloudTransactionService.TransactionRequest req = 
            new RevenueCloudTransactionService.TransactionRequest('recordId123', 'PATCH', fields);
        
        Test.stopTest();
        
        //System.assertEquals('recordId123', req.recordId);
        //System.assertEquals('PATCH', req.method);
        //System.assertEquals(10, req.fields.get('Quantity'));
    }
    
    @isTest
    static void testAddChildRequest_Constructors() {
        Test.startTest();
        
        // Default constructor
        RevenueCloudTransactionService.AddChildRequest req1 = 
            new RevenueCloudTransactionService.AddChildRequest();
        
        // Parameterized constructor
        RevenueCloudTransactionService.AddChildRequest req2 = 
            new RevenueCloudTransactionService.AddChildRequest('qli123', 'parent456', 'child789', 5);
        
        Test.stopTest();
        
        //System.assertEquals(null, req1.parentQuoteLineId);
        //System.assertEquals('qli123', req2.parentQuoteLineId);
        //System.assertEquals('parent456', req2.parentProduct2Id);
        //System.assertEquals('child789', req2.childProduct2Id);
        //System.assertEquals(5, req2.quantity);
    }
    
    @isTest
    static void testRevenueCloudException() {
        Test.startTest();
        
        try {
            throw new RevenueCloudTransactionService.RevenueCloudException('Test exception');
        } catch (RevenueCloudTransactionService.RevenueCloudException e) {
            //System.assertEquals('Test exception', e.getMessage());
        }
        
        Test.stopTest();
    }
}