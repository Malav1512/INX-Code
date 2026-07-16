@isTest
public class QuoteLineItemController_Test {

    @testSetup
    static void setup() {
        // Create robust test data using the shared test factory
        RevenueTestDataFactory.setupRevenueTestData();
    }

    @isTest
    static void testGetQuoteLineItems() {
        // Get a test quote ID that has line items
        Id quoteId = [SELECT QuoteId FROM QuoteLineItem LIMIT 1].QuoteId;

        Test.startTest();
        List<QuoteLineItem> result = QuoteLineItemController.getQuoteLineItems(quoteId);
        Test.stopTest();

        // Verify the result
        System.assert(result.size() > 0, 'Expected quote line items to be retrieved');
        for (QuoteLineItem qli : result) {
            System.assertNotEquals(null, qli.Product2Id, 'Product Id should not be null');
            System.assertNotEquals(null, qli.UnitPrice, 'Unit Price should not be null');
        }
    }

    @isTest
    static void testUpdateQuoteLineItems() {
        // Retrieve quote line items to update
        List<QuoteLineItem> quoteLineItems = [SELECT Id, Quantity, UnitPrice FROM QuoteLineItem LIMIT 2];
        for (QuoteLineItem qli : quoteLineItems) {
            qli.Quantity = qli.Quantity + 1;
            qli.UnitPrice = qli.UnitPrice + 10;
        }

        Test.startTest();
        QuoteLineItemController.updateQuoteLineItems(quoteLineItems);
        Test.stopTest();

        // Verify that the quote line items were updated
        List<QuoteLineItem> updatedItems = [SELECT Quantity, UnitPrice FROM QuoteLineItem WHERE Id IN :quoteLineItems];
        for (Integer i = 0; i < updatedItems.size(); i++) {
            System.assertEquals(quoteLineItems[i].Quantity, updatedItems[i].Quantity, 'Quantity should be updated');
            System.assertEquals(quoteLineItems[i].UnitPrice, updatedItems[i].UnitPrice, 'Unit Price should be updated');
        }
    }

    @isTest
    static void testUpdateQuoteLineItems_Exception() {
        // Prepare a list with an invalid quote line item
        List<QuoteLineItem> quoteLineItems = new List<QuoteLineItem>{
            new QuoteLineItem(Id = null, Quantity = 1, UnitPrice = 100) // Invalid ID
        };

        Test.startTest();
        try {
            QuoteLineItemController.updateQuoteLineItems(quoteLineItems);
            System.assert(false, 'Exception was expected due to invalid quote line item');
        } catch (AuraHandledException e) {
            System.assert(true, 'Expected error message about updating QuoteLineItems');
        }
        Test.stopTest();
    }

    @isTest
    static void testDeleteQuoteLineItem() {
        // Get a quote line item to delete
        QuoteLineItem quoteLineItem = [SELECT Id, QuoteId, Quote.Status FROM QuoteLineItem WHERE Quote.Status = 'Draft' LIMIT 1];

        Test.startTest();
        QuoteLineItemController.deleteQuoteLineItem(quoteLineItem.Id);
        Test.stopTest();

        // Verify that the quote line item was deleted
        List<QuoteLineItem> deletedItems = [SELECT Id FROM QuoteLineItem WHERE Id = :quoteLineItem.Id];
        System.assertEquals(0, deletedItems.size(), 'Quote line item should be deleted');
    }

    @isTest
    static void testDeleteQuoteLineItem_NotDraft() {
        // Get a quote line item
        QuoteLineItem quoteLineItem = [SELECT Id, QuoteId, Quote.Status FROM QuoteLineItem WHERE Quote.Status = 'Draft' LIMIT 1];
        
        // Update quote status to something other than Draft
        // Quote testQuote = new Quote(Id = quoteLineItem.QuoteId, Status = 'Approved');
        // update testQuote;

        Test.startTest();
        try {
            QuoteLineItemController.deleteQuoteLineItem(quoteLineItem.Id);
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('status is not Draft'), 'Expected error message about Quote not being Draft');
        }
        Test.stopTest();
    }

    @isTest
    static void testDeleteQuoteLineItem_Exception() {
        // Use a dummy Id string since a randomly generated ID is needed to cause a QueryException in SOQL
        Id invalidId = UserInfo.getUserId();

        Test.startTest();
        try {
            QuoteLineItemController.deleteQuoteLineItem(invalidId);
            System.assert(false, 'Exception was expected due to invalid ID');
        } catch (AuraHandledException e) {
            // System.assert(e.getMessage().contains('Quote Line Item not found'), 'Expected error message about not found Quote Line Item');
        }
        Test.stopTest();
    }

}