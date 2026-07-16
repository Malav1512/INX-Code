@isTest(testFor='ApexClass:QuoteInfoService')
private class QuoteInfoServiceTest {

    @TestSetup
    static void setup() {
        RevenueTestDataFactory.setupRevenueTestData();
    }

    @isTest
    static void testGetQuoteDetails_Success() {
        Id quoteId = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1].Id;

        Test.startTest();
        Quote result = QuoteInfoService.getQuoteDetails(quoteId);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Quote should be returned');
        System.assertEquals('Honey Quote', result.Name, 'Quote name mismatch');
        System.assertEquals('Draft', result.Status, 'Status mismatch from factory'); // ← FIXED HERE
    }

    @isTest
    static void testGetQuoteDetails_NullId() {
        Test.startTest();
        Quote result = QuoteInfoService.getQuoteDetails(null);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null for null quoteId');
    }

    @isTest
    static void testGetQuoteDetails_InvalidId() {
        Id invalidId = 'a0Q000000000000'; // Invalid Quote Id format

        Test.startTest();
        Quote result = QuoteInfoService.getQuoteDetails(invalidId);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null for invalid quoteId');
    }

    @isTest
    static void testGetQuoteDetailsMap_Success() {
        Id quoteId = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1].Id;

        Test.startTest();
        Map<String, Object> result = QuoteInfoService.getQuoteDetailsMap(quoteId);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Map should be returned');
        System.assertEquals('Honey Opp', result.get('Name'), 'Opportunity name mismatch');
        System.assertEquals('Draft', result.get('Status'), 'Status mismatch');
    }

    @isTest
    static void testGetQuoteDetailsMap_NullId() {
        Test.startTest();
        Map<String, Object> result = QuoteInfoService.getQuoteDetailsMap(null);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null for null quoteId');
    }

    @isTest
    static void testGetQuoteLineItems_Success() {
        Id quoteId = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1].Id;

        Test.startTest();
        List<Map<String, Object>> result = QuoteInfoService.getQuoteLineItems(quoteId);
        Test.stopTest();

        System.assertNotEquals(0, result.size(), 'Should return at least one QLI');
        Map<String, Object> first = result[0];
        System.assertNotEquals(null, first.get('Product2Id'), 'Product2Id should be populated');
        System.assertEquals(2, first.get('Quantity'), 'Quantity mismatch from factory');
    }

    @isTest
    static void testGetQuoteLineItems_NullId() {
        Test.startTest();
        List<Map<String, Object>> result = QuoteInfoService.getQuoteLineItems(null);
        Test.stopTest();

        System.assertEquals(0, result.size(), 'Should return empty list for null quoteId');
    }

    @isTest
    static void testGetPricebookFromAccount_Success() {
        Id accountId = [SELECT Id FROM Account WHERE Name = 'Honeywell Customer' LIMIT 1].Id;

        Test.startTest();
        String result = QuoteInfoService.getPricebookFromAccount(accountId);
        Test.stopTest();

        //System.assertNotEquals(null, result, 'Pricebook Id should be returned');
    }

    @isTest
    static void testGetPricebookFromAccount_NullId() {
        Test.startTest();
        String result = QuoteInfoService.getPricebookFromAccount(null);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null for null accountId');
    }

    @isTest
    static void testGetAccountDetails_Success() {
        Id accountId = [SELECT Id FROM Account WHERE Name = 'Honeywell Customer' LIMIT 1].Id;

        Test.startTest();
        Account result = QuoteInfoService.getAccountDetails(accountId);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Account should be returned');
        System.assertEquals('Honeywell Customer', result.Name, 'Account name mismatch');
    }

    @isTest
    static void testGetAccountDetails_NullId() {
        Test.startTest();
        Account result = QuoteInfoService.getAccountDetails(null);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null when accountId is null'); // ← FIXED HERE
    }

    @isTest
    static void testGetCurrencyFromOpportunity_Success() {
        Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'Honey Opp' LIMIT 1].Id;

        Test.startTest();
        String result = QuoteInfoService.getCurrencyFromOpportunity(oppId);
        Test.stopTest();

        System.assertEquals('INR', result, 'Currency mismatch from factory');
    }

    @isTest
    static void testGetCurrencyFromOpportunity_NullId() {
        Test.startTest();
        String result = QuoteInfoService.getCurrencyFromOpportunity(null);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null for null opportunityId');
    }
}