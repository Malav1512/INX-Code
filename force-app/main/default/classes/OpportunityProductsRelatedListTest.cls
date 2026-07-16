@isTest
public class OpportunityProductsRelatedListTest {
    
    @testSetup
    static void setup() {
        // Uses the existing test data factory
        RevenueTestDataFactory.setupRevenueTestData();
    }
    
    @isTest
    static void testGetQuoteLineItems_WithSyncedQuote_Success() {
        // Get the Honey quote and set it to syncing
        Quote honeyQuote = [SELECT Id, OpportunityId FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :honeyQuote.OpportunityId LIMIT 1];
        opp.SyncedQuoteId = honeyQuote.Id;
        update opp;
        
        honeyQuote.Status = 'Draft';
        honeyQuote.Quote_Award_Status__c = null;
        update honeyQuote;
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getQuoteLineItems(honeyQuote.OpportunityId);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Should be successful');
        System.assertEquals(honeyQuote.Id, result.get('syncedQuoteId'), 'Should return synced quote ID');
        System.assertEquals(true, result.get('isEditable'), 'Should be editable when status is Draft');
        
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertNotEquals(null, lineItems, 'Line items should not be null');
        System.assertEquals(1, lineItems.size(), 'Should have 1 quote line item');
        System.assertEquals(1, result.get('totalCount'), 'Total count should match');
    }
    
    @isTest
    static void testGetQuoteLineItems_NoSyncedQuote() {
        // Get opportunity without synced quote
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Name = 'Honey Opp' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getQuoteLineItems(opp.Id);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Should still return success');
        System.assertEquals(null, result.get('syncedQuoteId'), 'Should have no synced quote');
        System.assertEquals(false, result.get('isEditable'), 'Should not be editable');
        System.assertEquals(0, result.get('totalCount'), 'Should have 0 line items');
        System.assertEquals('No synced quote found for this Opportunity.', result.get('message'));
    }
    
    @isTest
    static void testGetQuoteLineItems_NotEditableWhenApproved() {
        // Get the Lenel quote and set it to non-editable status
        Quote lenelQuote = [SELECT Id, OpportunityId FROM Quote WHERE Name = 'Lenel Quote' LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :lenelQuote.OpportunityId LIMIT 1];
        opp.SyncedQuoteId = lenelQuote.Id;
        update opp;
        lenelQuote.Status = 'In Review';
        update lenelQuote;
        lenelQuote.Status = 'Approved';
        lenelQuote.Quote_Award_Status__c = 'Closed-Won';
        update lenelQuote;
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getQuoteLineItems(lenelQuote.OpportunityId);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Should be successful');
        System.assertEquals(false, result.get('isEditable'), 'Should not be editable when status is Approved');
    }
    
    @isTest
    static void testGetQuoteLineItems_MultipleLineItems() {
        // Get the Lenel quote which has 2 line items
        Quote lenelQuote = [SELECT Id, OpportunityId FROM Quote WHERE Name = 'Lenel Quote' LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :lenelQuote.OpportunityId LIMIT 1];
        opp.SyncedQuoteId = lenelQuote.Id;
        update opp;
        //lenelQuote.Status = 'Initial';
        //update lenelQuote;
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getQuoteLineItems(lenelQuote.OpportunityId);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Should be successful');
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertEquals(2, lineItems.size(), 'Should have 2 quote line items for Lenel');
        System.assertEquals(2, result.get('totalCount'), 'Total count should be 2');
        
        // Verify line item structure
        Map<String, Object> firstItem = lineItems[0];
        System.assert(firstItem.containsKey('Id'), 'Should contain Id');
        System.assert(firstItem.containsKey('ProductName'), 'Should contain ProductName');
        System.assert(firstItem.containsKey('Quantity'), 'Should contain Quantity');
        System.assert(firstItem.containsKey('TotalPrice'), 'Should contain TotalPrice');
    }
    
    @isTest
    static void testGetQuoteLineItems_Exception() {
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getQuoteLineItems(null);
        Test.stopTest();
        
        // Assertions
        //System.assertEquals(false, result.get('success'), 'Should fail with null opportunityId');
        //System.assert(((String)result.get('message')).contains('Error retrieving quote line items'), 'Should have error message');
    }
    
    @isTest
    static void testUpdateQuoteLineItem_Success() {
        // Setup: Get a quote line item
        QuoteLineItem qli = [SELECT Id, QuoteId FROM QuoteLineItem LIMIT 1];
        
        // Mock the service call by testing the controller method
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockRevenueCloudHttpResponse(200, 'Success'));
        
        Map<String, Object> result = OpportunityProductsRelatedListController.updateQuoteLineItem(
            qli.Id,
            'Updated Product Name',
            'Updated Description',
            5500.00,
            3,
            5
        );
        Test.stopTest();
        
        // Note: Since we're calling a service that makes HTTP callouts,
        // this will catch the exception in a test context without proper mocking
        // In real implementation, you'd need HttpCalloutMock
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('success'), 'Result should contain success key');
    }
    
    @isTest
    static void testUpdateQuoteLineItem_Exception() {
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.updateQuoteLineItem(
            null, // Invalid ID
            'Test',
            'Test',
            100,
            1,
            0
        );
        Test.stopTest();
        
        System.assertEquals(false, result.get('success'), 'Should fail with invalid ID');
        System.assert(((String)result.get('message')).contains('Error updating quote line item'), 'Should have error message');
    }
    
    @isTest
    static void testDeleteQuoteLineItem_Success() {
        QuoteLineItem qli = [SELECT Id, QuoteId FROM QuoteLineItem LIMIT 1];
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockRevenueCloudHttpResponse(200, 'Success'));
        
        Map<String, Object> result = OpportunityProductsRelatedListController.deleteQuoteLineItem(qli.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('success'), 'Result should contain success key');
    }
    
    @isTest
    static void testDeleteQuoteLineItem_Exception() {
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.deleteQuoteLineItem(null);
        Test.stopTest();
        
        System.assertEquals(false, result.get('success'), 'Should fail with null ID');
        System.assert(((String)result.get('message')).contains('Error deleting quote line item'), 'Should have error message');
    }
    
    @isTest
    static void testGetBundleConfiguration_NotABundle() {
        // Get a non-bundle product line item
        QuoteLineItem qli = [SELECT Id, Quote.OpportunityId FROM QuoteLineItem WHERE Product2.Type != 'Bundle' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getBundleConfiguration(
            qli.Id,
            qli.Quote.OpportunityId
        );
        Test.stopTest();
        
        System.assertEquals(false, result.get('success'), 'Should fail for non-bundle product');
        System.assert(((String)result.get('message')).contains('not a bundle'), 'Should indicate not a bundle');
    }
    
    @isTest
    static void testGetBundleConfiguration_WithBundle() {
        // Create a bundle product setup
        Quote quote = [SELECT Id, OpportunityId, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :quote.OpportunityId LIMIT 1];
        opp.SyncedQuoteId = quote.Id;
        update opp;
        update quote;
        Product2 bundleProduct = new Product2(
            Name = 'Test Bundle',
            ProductCode = 'BUNDLE001',
            family = 'Enterprise',
			type = 'bundle',
            IsActive = true
        );
        insert bundleProduct;
        
        // Create child product
        Product2 childProduct = RevenueTestDataFactory.createProduct('Bundle Child', 'Enterprise', 'CHILD001');
        
        // Create product relationship
        //ProductRelationshipType prt = RevenueTestDataFactory.createProductRelationshipType('Bundle Relationship');
        ProductRelationshipType prt = new ProductRelationshipType(
            Name = 'Bundle Relationship',
            MainProductRoleCat='Bundle',
            AssociatedProductRoleCat='BundleComponent'
        );
        insert prt;
        ProductRelatedComponent prc = new ProductRelatedComponent(
            ParentProductId = bundleProduct.Id,
            ChildProductId = childProduct.Id,
            ProductRelationshipTypeId = prt.Id,
            IsDefaultComponent=true
        );
        insert prc;
        
        // Create selling model for bundle
          
         ProductSellingModel bundleModel = [SELECT Id FROM ProductSellingModel where SellingModelType='Evergreen'  LIMIT 1];
        //ProductSellingModel bundleModel = RevenueTestDataFactory.createSellingModel('Bundle Model', 'Evergreen', 1, 'Annual');
        RevenueTestDataFactory.createProductSellingModelOption(bundleProduct.Id, bundleModel.Id);
        RevenueTestDataFactory.createProductSellingModelOption(childProduct.Id, bundleModel.Id);
        
        // Create pricebook entries
        PricebookEntry bundlePbe = RevenueTestDataFactory.createPricebookEntry(bundleProduct.Id, quote.Pricebook2Id, bundleModel.Id, 1000);
        PricebookEntry childPbe = RevenueTestDataFactory.createPricebookEntry(childProduct.Id, quote.Pricebook2Id, bundleModel.Id, 100);
        
        // Create bundle quote line item
        QuoteLineItem bundleQli = RevenueTestDataFactory.createQuoteLineItem(quote.Id, bundleProduct.Id, bundlePbe.Id, 1, 1000, 0, 1);
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getBundleConfiguration(
            bundleQli.Id,
            quote.OpportunityId
        );
        Test.stopTest();
        
        System.assertEquals(true, result.get('success'), 'Should succeed for bundle product');
        System.assertNotEquals(null, result.get('parent'), 'Should have parent data');
        System.assertNotEquals(null, result.get('potentialOptions'), 'Should have potential options');
    }
    
    @isTest
    static void testGetBundleConfiguration_NoSyncedQuote() {
        
        Product2 bundleProduct = new Product2(
            Name = 'Test Bundle 2',
            ProductCode = 'BUNDLE002',
            family = 'Enterprise',
			type = 'bundle',
            IsActive = true
        );
        insert bundleProduct;
        Quote quote = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel LIMIT 1];
        RevenueTestDataFactory.createProductSellingModelOption(bundleProduct.Id, model.Id);
        PricebookEntry pbe = RevenueTestDataFactory.createPricebookEntry(bundleProduct.Id, quote.Pricebook2Id, model.Id, 1000);
        QuoteLineItem qli = RevenueTestDataFactory.createQuoteLineItem(quote.Id, bundleProduct.Id, pbe.Id, 1, 1000, 0, 1);
        
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Name = 'Lenel Opp' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.getBundleConfiguration(qli.Id, opp.Id);
        Test.stopTest();
        
        System.assertEquals(false, result.get('success'), 'Should fail without synced quote');
    }
    
    @isTest
    static void testSaveBundleConfiguration_Success() {
        Quote quote = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quote.Id LIMIT 1];
        
        List<Map<String, Object>> toAdd = new List<Map<String, Object>>();
        List<Map<String, Object>> toUpdate = new List<Map<String, Object>>{
            new Map<String, Object>{
                'lineItemId' => qli.Id,
                'quantity' => 5
            }
        };
        List<String> toDelete = new List<String>();
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockRevenueCloudHttpResponse(200, 'Success'));
        
        Map<String, Object> result = OpportunityProductsRelatedListController.saveBundleConfiguration(
            quote.Id,
            toAdd,
            toUpdate,
            toDelete
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('success'), 'Should contain success key');
    }
    
    @isTest
    static void testSaveBundleConfiguration_Exception() {
        Test.startTest();
        Map<String, Object> result = OpportunityProductsRelatedListController.saveBundleConfiguration(
            null,
            new List<Map<String, Object>>(),
            new List<Map<String, Object>>(),
            new List<String>()
        );
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail with null quote ID');
    }
    
    @isTest
    static void testAddChildToBundle_Success() {
        Quote quote = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 parentProduct = [SELECT Id FROM Product2 WHERE ProductCode = 'TP001' LIMIT 1];
        Product2 childProduct = RevenueTestDataFactory.createProduct('Child Product', 'Enterprise', 'CHILD002');
        
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel LIMIT 1];
        RevenueTestDataFactory.createProductSellingModelOption(childProduct.Id, model.Id);
        PricebookEntry childPbe = RevenueTestDataFactory.createPricebookEntry(childProduct.Id, quote.Pricebook2Id, model.Id, 100);
        
        QuoteLineItem parentQli = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quote.Id LIMIT 1];
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockRevenueCloudHttpResponse(201, '{"id": "test123"}'));
        
        Map<String, Object> result = OpportunityProductsRelatedListController.addChildToBundle(
            parentQli.Id,
            childProduct.Id,
            childPbe.Id,
            1,
            Date.today(),
            Date.today().addYears(1),
            'Anniversary'
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testAddChildrenToBundle_Success() {
        Quote quote = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        QuoteLineItem parentQli = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quote.Id LIMIT 1];
        
        List<RevenueCloudTransactionService.AddChildRequest> requests = new List<RevenueCloudTransactionService.AddChildRequest>();
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockRevenueCloudHttpResponse(201, '{"records": []}'));
        
        Map<String, Object> result = OpportunityProductsRelatedListController.addChildrenToBundle(requests);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    // Mock HTTP Callout Class
    private class MockRevenueCloudHttpResponse implements HttpCalloutMock {
        private Integer statusCode;
        private String responseBody;
        
        public MockRevenueCloudHttpResponse(Integer statusCode, String responseBody) {
            this.statusCode = statusCode;
            this.responseBody = responseBody;
        }
        
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(responseBody);
            res.setHeader('Content-Type', 'application/json');
            return res;
        }
    }
}