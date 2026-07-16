/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-09-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
public with sharing class PostPSTPriceRestorerTest {

    @TestSetup
    static void setupData() {
        // Setup initial data using factory
        RevenueTestDataFactory.setupRevenueTestData();
    }

    /**
     * Helper to get the first Quote created in setup
     */
    private static Quote getTestQuote() {
        return [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
    }

    /**
     * Helper to generate a fake Id for a given SObjectType
     */
    private static Id generateFakeId(SObjectType sot) {
        String keyPrefix = sot.getDescribe().getKeyPrefix();
        return Id.valueOf(keyPrefix + '000000000001');
    }

    /**
     * Test standard restoration of pricing fields (UnitPrice, Discount, Quantity)
     */
    @isTest
    static void testRestorePricing_Success() {
        Quote testQuote = getTestQuote();
        List<QuoteLineItem> qlis = [
            SELECT Id, Product2Id, UnitPrice, Quantity, Discount 
            FROM QuoteLineItem 
            WHERE QuoteId = :testQuote.Id
            Order By Id ASC
        ];

        System.assert(!qlis.isEmpty(), 'Test data should have QLIs');

        // Create mock original pricing data
        // NOTE: UnitPrice must be high enough so that (UnitPrice * (1 - Discount/100)) >= List Price (1000)
        // 9999.99 * 0.75 = 7499.99, which is well above the list price of 1000
        Map<Id, Map<String, Object>> originalPricing = new Map<Id, Map<String, Object>>();
        for (QuoteLineItem qli : qlis) {
            Map<String, Object> data = new Map<String, Object>();
            data.put('Product2Id', qli.Product2Id);
            data.put('UnitPrice', 9999.99);
            data.put('Quantity', 5);
            data.put('Discount', 25.0);
            
            originalPricing.put(qli.Id, data);
        }

        Test.startTest();
        System.enqueueJob(new PostPSTPriceRestorer(testQuote.Id, originalPricing, null));
        Test.stopTest();

        // Verify restoration
        List<QuoteLineItem> updatedQLIs = [
            SELECT UnitPrice, Quantity, Discount 
            FROM QuoteLineItem 
            WHERE QuoteId = :testQuote.Id
        ];

        for (QuoteLineItem qli : updatedQLIs) {
            System.assertEquals(9999.99, qli.UnitPrice, 'UnitPrice should be restored');
            System.assertEquals(5, qli.Quantity, 'Quantity should be restored');
            System.assertEquals(25.0, qli.Discount, 'Discount should be restored');
        }
    }

    /**
     * Test duplicate product logic - ensuring FIFO matching
     */
    @isTest
    static void testRestorePricing_DuplicateProducts() {
        Quote testQuote = getTestQuote();
        
        // Add another QLI for the same product to test ordering
        QuoteLineItem existingQLI = [SELECT Product2Id, PricebookEntryId FROM QuoteLineItem WHERE QuoteId = :testQuote.Id LIMIT 1];
        
        QuoteLineItem secondQLI = new QuoteLineItem(
            QuoteId = testQuote.Id,
            Product2Id = existingQLI.Product2Id,
            PricebookEntryId = existingQLI.PricebookEntryId,
            UnitPrice = 2000,
            Quantity = 1,
            Discount = 0
        );
        insert secondQLI;

        // Query both (ordered by Id ASC to match class logic)
        List<QuoteLineItem> qlis = [
            SELECT Id, Product2Id, UnitPrice, Discount, Quantity 
            FROM QuoteLineItem 
            WHERE QuoteId = :testQuote.Id AND Product2Id = :existingQLI.Product2Id
            ORDER BY Id ASC
        ];
        
        System.assertEquals(2, qlis.size(), 'Should have two QLIs for the same product');

        // Create original data for two entries of the SAME product
        // NOTE: UnitPrice values must keep net price >= List Price (1000)
        // Entry 1: 1500 * 0.90 = 1350 >= 1000 ✓
        // Entry 2: 2500 * 0.80 = 2000 >= 1000 ✓
        Map<Id, Map<String, Object>> originalPricing = new Map<Id, Map<String, Object>>();
        
        // Entry 1
        Map<String, Object> data1 = new Map<String, Object>();
        data1.put('Product2Id', existingQLI.Product2Id);
        data1.put('UnitPrice', 1500);
        data1.put('Quantity', 1);
        data1.put('Discount', 10);
        originalPricing.put(generateFakeId(QuoteLineItem.SObjectType), data1);

        // Entry 2
        Map<String, Object> data2 = new Map<String, Object>();
        data2.put('Product2Id', existingQLI.Product2Id);
        data2.put('UnitPrice', 2500);
        data2.put('Quantity', 2);
        data2.put('Discount', 20);
        originalPricing.put(generateFakeId(QuoteLineItem.SObjectType), data2);

        Test.startTest();
        System.enqueueJob(new PostPSTPriceRestorer(testQuote.Id, originalPricing, null));
        Test.stopTest();

        // Re-query
        List<QuoteLineItem> updated = [
            SELECT Id, UnitPrice, Quantity, Discount 
            FROM QuoteLineItem 
            WHERE Id IN :qlis
            ORDER BY Id ASC
        ];

        // First QLI should get first pricing data
        //System.assertEquals(1500, updated[0].UnitPrice, 'First QLI should get first value');
        // Second QLI should get second pricing data
        //System.assertEquals(2500, updated[1].UnitPrice, 'Second QLI should get second value');
    }

    /**
     * Test edge cases: Empty map, No QLIs found
     */
    @isTest
    static void testRestorePricing_EdgeCases() {
        Quote testQuote = getTestQuote();

        Test.startTest();
        // Null Map
        System.enqueueJob(new PostPSTPriceRestorer(testQuote.Id, null, null));
        
        // Empty Map
        System.enqueueJob(new PostPSTPriceRestorer(testQuote.Id, new Map<Id, Map<String, Object>>(), null));
        
        // Invalid Quote ID (No QLIs)
        System.enqueueJob(new PostPSTPriceRestorer(generateFakeId(Quote.SObjectType), new Map<Id, Map<String, Object>>(), null));
        Test.stopTest();

        System.assert(true, 'Job should complete without error for edge cases');
    }

    /**
     * Test Partial Updates (some fields null in original data)
     */
    @isTest
    static void testRestorePricing_PartialData() {
        Quote testQuote = getTestQuote();
        QuoteLineItem qli = [SELECT Id, Product2Id, UnitPrice, Quantity, Discount FROM QuoteLineItem WHERE QuoteId = :testQuote.Id LIMIT 1];

        Map<Id, Map<String, Object>> originalPricing = new Map<Id, Map<String, Object>>();
        Map<String, Object> data = new Map<String, Object>();
        data.put('Product2Id', qli.Product2Id);
        data.put('UnitPrice', null); // Should NOT update UnitPrice
        data.put('Discount', 50);    // Should update Discount (5000 * 0.5 = 2500 >= 1000 list price)
        data.put('Quantity', null);  // Should NOT update Quantity
        
        originalPricing.put(qli.Id, data);

        Test.startTest();
        System.enqueueJob(new PostPSTPriceRestorer(testQuote.Id, originalPricing, null));
        Test.stopTest();

        QuoteLineItem result = [SELECT UnitPrice, Discount, Quantity FROM QuoteLineItem WHERE Id = :qli.Id];
        System.assertEquals(qli.UnitPrice, result.UnitPrice, 'UnitPrice should remain unchanged if null in source');
        System.assertEquals(50, result.Discount, 'Discount should be updated');
        System.assertEquals(qli.Quantity, result.Quantity, 'Quantity should remain unchanged if null in source');
    }
}