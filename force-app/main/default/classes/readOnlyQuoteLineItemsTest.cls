/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : readOnlyQuoteLineItemsTest
 * Author          : <YourName>
 * Created Date    : Feb 9, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 9, 2026
 * Description     : Test class for readOnlyQuoteLineItems
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 9, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
@isTest
private class readOnlyQuoteLineItemsTest {
    
    /**
     * Test data setup method
     */
    @testSetup
    static void setupTestData() {
        // Initialize custom setting for quote number generation
        currentQuoteNumber__c quoteNumberSetting = new currentQuoteNumber__c();
        quoteNumberSetting.currentQuoteNumber__c = 1;
        quoteNumberSetting.currentQuoteNumberIndia__c = 1;
        insert quoteNumberSetting;
        
        // Create Account
        Account testAccount = new Account(
            Name = 'Test Account'
        );
        insert testAccount;
        
        // Create Opportunity
        Opportunity testOpp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = testAccount.Id,
            StageName = 'Prospecting',
            Opportunity_tagging__c = 'Enterprise',
            CloseDate = Date.today().addDays(30)
        );
        insert testOpp;
        
        // Get Standard Pricebook Id
        Id standardPricebookId = Test.getStandardPricebookId();
        
        // Create Products
        List<Product2> products = new List<Product2>();
        products.add(new Product2(
            Name = 'Test Product 1',
            ProductCode = 'PROD001',
            Family = 'Hardware',
            IsActive = true
        ));
        products.add(new Product2(
            Name = 'Test Product 2',
            ProductCode = 'PROD002',
            Family = 'Software',
            IsActive = true
        ));
        insert products;
        
        // Create Pricebook Entries for Standard Pricebook
        List<PricebookEntry> pricebookEntries = new List<PricebookEntry>();
        for (Product2 prod : products) {
            pricebookEntries.add(new PricebookEntry(
                Pricebook2Id = standardPricebookId,
                Product2Id = prod.Id,
                UnitPrice = 100.00,
                IsActive = true
            ));
        }
        insert pricebookEntries;
        
        // Create Quote with Standard Pricebook
        Quote testQuote = new Quote(
            Name = 'Test Quote',
            OpportunityId = testOpp.Id,
            Pricebook2Id = standardPricebookId,
            Status = 'Draft'
        );
        insert testQuote;
        
        // Re-query pricebook entries to get IDs
        pricebookEntries = [SELECT Id, Product2Id FROM PricebookEntry WHERE Pricebook2Id = :standardPricebookId];
        
        // Create Quote Line Items
        List<QuoteLineItem> qliList = new List<QuoteLineItem>();
        Integer counter = 1;
        for (PricebookEntry pbe : pricebookEntries) {
            qliList.add(new QuoteLineItem(
                QuoteId = testQuote.Id,
                PricebookEntryId = pbe.Id,
                Product2Id = pbe.Product2Id,
                Quantity = counter * 10,
                UnitPrice = 100.00,
                Discount = 5.0,
                SortOrder = counter
            ));
            counter++;
        }
        insert qliList;
    }
    
    /**
     * Test successful retrieval of quote line items
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_Success() {
        // Get test data
        Quote testQuote = [SELECT Id FROM Quote WHERE Name = 'Test Quote' LIMIT 1];
        Integer qliCount = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :testQuote.Id];
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(testQuote.Id);
        Test.stopTest();
        
        // Assertions
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(true, result.get('success'), 'Success flag should be true');
        System.assertEquals(null, result.get('message'), 'Message should be null for successful operation');
        
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertNotEquals(null, lineItems, 'Line items list should not be null');
        System.assertEquals(qliCount, lineItems.size(), 'Should return correct number of quote line items');
        System.assertEquals(qliCount, result.get('totalCount'), 'Total count should match');
        
        // Verify first line item structure if exists
        if (!lineItems.isEmpty()) {
            Map<String, Object> firstItem = lineItems[0];
            System.assert(firstItem.containsKey('Id'), 'Item should contain Id');
            System.assert(firstItem.containsKey('QuoteId'), 'Item should contain QuoteId');
            System.assert(firstItem.containsKey('ProductName'), 'Item should contain ProductName');
            System.assert(firstItem.containsKey('Product2Name'), 'Item should contain Product2Name');
            System.assert(firstItem.containsKey('ProductCode'), 'Item should contain ProductCode');
            System.assert(firstItem.containsKey('ProductFamily'), 'Item should contain ProductFamily');
            System.assert(firstItem.containsKey('ProductType'), 'Item should contain ProductType');
            System.assert(firstItem.containsKey('ListPrice'), 'Item should contain ListPrice');
            System.assert(firstItem.containsKey('UnitPrice'), 'Item should contain UnitPrice');
            System.assert(firstItem.containsKey('Quantity'), 'Item should contain Quantity');
            System.assert(firstItem.containsKey('Subtotal'), 'Item should contain Subtotal');
            System.assert(firstItem.containsKey('Discount'), 'Item should contain Discount');
            System.assert(firstItem.containsKey('TotalPrice'), 'Item should contain TotalPrice');
            System.assert(firstItem.containsKey('OpportunityName'), 'Item should contain OpportunityName');
            
            // Verify data values
            System.assertEquals(testQuote.Id, firstItem.get('QuoteId'), 'QuoteId should match');
            System.assertEquals('Test Opportunity', firstItem.get('OpportunityName'), 'Opportunity name should match');
        }
    }
    
    /**
     * Test retrieval with no quote line items
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_NoLineItems() {
        // Create a new quote without line items
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        Quote emptyQuote = new Quote(
            Name = 'Empty Quote',
            OpportunityId = testOpp.Id,
            Status = 'Draft'
        );
        insert emptyQuote;
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(emptyQuote.Id);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Success flag should be true');
        System.assertEquals(null, result.get('message'), 'Message should be null');
        
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertNotEquals(null, lineItems, 'Line items list should not be null');
        System.assertEquals(0, lineItems.size(), 'Should return 0 quote line items');
        System.assertEquals(0, result.get('totalCount'), 'Total count should be 0');
    }
    
    /**
     * Test error handling with invalid quote ID
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_InvalidQuoteId() {
        // Use a fake ID that doesn't exist
        String fakeQuoteId = '0Q0000000000000';
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(fakeQuoteId);
        Test.stopTest();
        
        // Assertions - should handle gracefully and return empty list
        System.assertNotEquals(null, result, 'Result should not be null');
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertNotEquals(null, lineItems, 'Line items list should not be null');
        System.assertEquals(0, lineItems.size(), 'Should return 0 quote line items for invalid ID');
    }
    
    /**
     * Test handling with null quote ID - returns success with empty list (SOQL handles null gracefully)
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_NullQuoteId() {
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(null);
        Test.stopTest();
        
        // Assertions - SOQL with null bind returns empty result, handled as success with no items
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(true, result.get('success'), 'Success flag should be true (SOQL handles null gracefully)');
        
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertNotEquals(null, lineItems, 'Line items list should not be null');
        System.assertEquals(0, lineItems.size(), 'Should return empty list');
        System.assertEquals(0, result.get('totalCount'), 'Total count should be 0');
    }
    
    /**
     * Test quote line items additional retrieval
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_AdditionalItems() {
        // Get existing quote
        Quote testQuote = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Test Quote' LIMIT 1];
        
        // Get pricebook entry for the same pricebook as the quote
        PricebookEntry pbe = [SELECT Id, Product2Id FROM PricebookEntry 
                              WHERE Pricebook2Id = :testQuote.Pricebook2Id LIMIT 1];
        
        // Create an additional quote line item
        QuoteLineItem additionalQLI = new QuoteLineItem(
            QuoteId = testQuote.Id,
            PricebookEntryId = pbe.Id,
            Product2Id = pbe.Product2Id,
            Quantity = 5,
            UnitPrice = 100.00,
            SortOrder = 3
        );
        insert additionalQLI;
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(testQuote.Id);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Success flag should be true');
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assert(lineItems.size() >= 1, 'Should return quote line items');
        
        // Find the additional item
        Boolean foundAdditionalItem = false;
        for (Map<String, Object> item : lineItems) {
            if (item.get('Id') == additionalQLI.Id) {
                foundAdditionalItem = true;
            }
        }
        System.assert(foundAdditionalItem, 'Should find additional item');
    }
    
    /**
     * Test quote line items with various product field values
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_ProductFields() {
        // Get test data
        Quote testQuote = [SELECT Id FROM Quote WHERE Name = 'Test Quote' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(testQuote.Id);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Success flag should be true');
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        
        // Verify product fields are populated correctly
        for (Map<String, Object> item : lineItems) {
            System.assertNotEquals(null, item.get('Product2Id'), 'Product2Id should not be null');
            // Product2Name, ProductCode, ProductFamily should exist (may be empty string but not null)
            System.assert(item.containsKey('Product2Name'), 'Should contain Product2Name key');
            System.assert(item.containsKey('ProductCode'), 'Should contain ProductCode key');
            System.assert(item.containsKey('ProductFamily'), 'Should contain ProductFamily key');
        }
    }
    
    /**
     * Test bulk retrieval performance
     */
    @isTest
    static void testGetReadOnlyQuoteLineItems_BulkData() {
        // Get test quote with its pricebook
        Quote testQuote = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Test Quote' LIMIT 1];
        
        // Get pricebook entry for the same pricebook as the quote
        PricebookEntry pbe = [SELECT Id, Product2Id FROM PricebookEntry 
                              WHERE Pricebook2Id = :testQuote.Pricebook2Id LIMIT 1];
        
        // Get initial count
        Integer initialCount = [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :testQuote.Id];
        
        // Create additional quote line items to test bulk handling
        List<QuoteLineItem> bulkQLIs = new List<QuoteLineItem>();
        for (Integer i = 0; i < 50; i++) {
            bulkQLIs.add(new QuoteLineItem(
                QuoteId = testQuote.Id,
                PricebookEntryId = pbe.Id,
                Product2Id = pbe.Product2Id,
                Quantity = i + 1,
                UnitPrice = 100.00,
                SortOrder = i + 10
            ));
        }
        insert bulkQLIs;
        
        Test.startTest();
        Map<String, Object> result = readOnlyQuoteLineItems.getReadOnlyQuoteLineItems(testQuote.Id);
        Test.stopTest();
        
        // Assertions
        System.assertEquals(true, result.get('success'), 'Success flag should be true');
        List<Map<String, Object>> lineItems = (List<Map<String, Object>>) result.get('quoteLineItems');
        System.assertEquals(initialCount + 50, lineItems.size(), 'Should return all quote line items');
        System.assertEquals(initialCount + 50, result.get('totalCount'), 'Total count should match');
    }
}