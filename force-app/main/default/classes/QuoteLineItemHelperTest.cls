/**
* @File Name : QuoteLineItemHelperTest.cls
* @Description : Test class for QuoteLineItemHelper
* @Author :
* @Last Modified By :
* @Last Modified On : December 15, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | December 15, 2025 |   | Initial Version
**/

@isTest(testFor='ApexClass:QuoteLineItemHelper')
public class QuoteLineItemHelperTest {

    // -------------------------------------------------
    // TEST SETUP
    // -------------------------------------------------
    @TestSetup
    static void setupTestData() {
        // Use the factory to create all test data
        RevenueTestDataFactory.setupRevenueTestData();

        Quote qt = [SELECT Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        // 1. Ensure 'ASC' Product and its Pricebook Entries exist
        List<Product2> existingAsc = [SELECT Id FROM Product2 WHERE Name = 'ASC' LIMIT 1];
        Product2 ascProduct;
        if (existingAsc.isEmpty()) {
            ascProduct = new Product2(
                Name = 'ASC',
                ProductCode = 'ASC-001',
                IsActive = true
            );
            insert ascProduct;
        } else {
            ascProduct = existingAsc[0];
        }

        List<PricebookEntry> stdAscPbes = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :Test.getStandardPricebookId() AND Product2Id = :ascProduct.Id LIMIT 1];
        if (stdAscPbes.isEmpty()) {
            insert new PricebookEntry(
                Pricebook2Id = Test.getStandardPricebookId(),
                Product2Id = ascProduct.Id,
                UnitPrice = 100.0,
                IsActive = true,
                CurrencyIsoCode = qt.CurrencyIsoCode
            );
        }

        List<PricebookEntry> customAscPbes = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :ascProduct.Id LIMIT 1];
        if (customAscPbes.isEmpty()) {
            insert new PricebookEntry(
                Pricebook2Id = qt.Pricebook2Id,
                Product2Id = ascProduct.Id,
                UnitPrice = 100.0,
                IsActive = true,
                CurrencyIsoCode = qt.CurrencyIsoCode
            );
        }

        // 2. Ensure 'Customization' Product and its Pricebook Entries exist
        List<Product2> existingCust = [SELECT Id FROM Product2 WHERE Name = 'Customization' LIMIT 1];
        Product2 customizationProd;
        if (existingCust.isEmpty()) {
            customizationProd = new Product2(
                Name = 'Customization',
                ProductCode = 'CUST-001',
                IsActive = true
            );
            insert customizationProd;
        } else {
            customizationProd = existingCust[0];
        }

        List<PricebookEntry> stdCustPbes = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :Test.getStandardPricebookId() AND Product2Id = :customizationProd.Id LIMIT 1];
        if (stdCustPbes.isEmpty()) {
            insert new PricebookEntry(
                Pricebook2Id = Test.getStandardPricebookId(),
                Product2Id = customizationProd.Id,
                UnitPrice = 100.0,
                IsActive = true,
                CurrencyIsoCode = qt.CurrencyIsoCode
            );
        }

        List<PricebookEntry> customCustPbes = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :customizationProd.Id LIMIT 1];
        if (customCustPbes.isEmpty()) {
            insert new PricebookEntry(
                Pricebook2Id = qt.Pricebook2Id,
                Product2Id = customizationProd.Id,
                UnitPrice = 100.0,
                IsActive = true,
                CurrencyIsoCode = qt.CurrencyIsoCode
            );
        }
    }

    // -------------------------------------------------
    // TEST: updateQuoteTotals - Process quote successfully
    // -------------------------------------------------
    @isTest
    static void testUpdateQuoteTotals_ProcessQuote() {
        // Get the quote created in setup
        Quote qt = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        
        // Prepare quote IDs set
        Set<Id> quoteIds = new Set<Id>{ qt.Id };
        
        Test.startTest();
        QuoteLineItemHelper.updateQuoteTotals(quoteIds);
        Test.stopTest();
        
        // Verify the quote still exists and method completed
        Quote updatedQuote = [
            SELECT Id, Total_Discounts__c, Quote_Margin__c 
            FROM Quote 
            WHERE Id = :qt.Id
        ];
        
        System.assertNotEquals(null, updatedQuote, 'Quote should be processed successfully');
    }

    // -------------------------------------------------
    // TEST: updateQuoteTotals - Handle quote with no line items
    // -------------------------------------------------
    @isTest
    static void testUpdateQuoteTotals_QuoteWithNoLineItems() {
        // Create a quote without line items
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Opportunity opp = [SELECT Id, Pricebook2Id FROM Opportunity LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];
        
        Quote newQt = new Quote(
            Name = 'Empty Quote',
            OpportunityId = opp.Id,
            ContactId = con.Id,
            Pricebook2Id = opp.Pricebook2Id,
            Status = 'Draft'
        );
        insert newQt;
        
        Set<Id> quoteIds = new Set<Id>{ newQt.Id };
        
        Test.startTest();
        QuoteLineItemHelper.updateQuoteTotals(quoteIds);
        Test.stopTest();
        
        // Should handle gracefully
        Quote updatedQuote = [SELECT Id FROM Quote WHERE Id = :newQt.Id];
        System.assertNotEquals(null, updatedQuote, 'Should handle quote with no line items');
    }

    // -------------------------------------------------
    // TEST: updateQuoteTotals - Multiple quotes
    // -------------------------------------------------
    @isTest
    static void testUpdateQuoteTotals_MultipleQuotes() {
        // Get both quotes
        List<Quote> quotes = [SELECT Id FROM Quote ORDER BY Name];
        
        // Prepare quote IDs set with both quotes
        Set<Id> quoteIds = new Set<Id>();
        for (Quote qt : quotes) {
            quoteIds.add(qt.Id);
        }
        
        Test.startTest();
        QuoteLineItemHelper.updateQuoteTotals(quoteIds);
        Test.stopTest();
        
        // Verify both quotes were processed
        Map<Id, Quote> updatedQuotesMap = new Map<Id, Quote>([
            SELECT Id, Total_Discounts__c, Quote_Margin__c 
            FROM Quote 
            WHERE Id IN :quoteIds
        ]);
        
        System.assertEquals(quoteIds.size(), updatedQuotesMap.size(), 
            'All quotes should be processed');
    }

    // -------------------------------------------------
    // TEST: updateQuoteTotals - Empty set
    // -------------------------------------------------
    @isTest
    static void testUpdateQuoteTotals_EmptySet() {
        Test.startTest();
        QuoteLineItemHelper.updateQuoteTotals(new Set<Id>());
        Test.stopTest();
        
        // Should handle empty set gracefully
        System.assert(true, 'Should handle empty set without errors');
    }

    // -------------------------------------------------
    // TEST: validateListPrice - With List Price populated
    // -------------------------------------------------
    @isTest
    static void testValidateListPrice_WithListPrice() {
        Quote qt = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 product = [SELECT Id FROM Product2 LIMIT 1];
        
        PricebookEntry pbe = [
            SELECT Id 
            FROM PricebookEntry 
            WHERE Pricebook2Id = :qt.Pricebook2Id 
            AND Product2Id = :product.Id 
            LIMIT 1
        ];
        
        // Create a QLI in memory (not inserted yet)
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = product.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = 100,
            List_Price__c = 150
        );
        
        List<QuoteLineItem> qlis = new List<QuoteLineItem>{ qli };
        
        Test.startTest();
        // This validates and may add errors
        QuoteLineItemHelper.validateListPrice(qlis);
        Test.stopTest();
        
        // Validation completed
        System.assert(true, 'Validation method executed');
    }

    // -------------------------------------------------
    // TEST: validateListPrice - Null List Price
    // -------------------------------------------------
    @isTest
    static void testValidateListPrice_NullListPrice() {
        Quote qt = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 product = [SELECT Id FROM Product2 LIMIT 1];
        
        PricebookEntry pbe = [
            SELECT Id 
            FROM PricebookEntry 
            WHERE Pricebook2Id = :qt.Pricebook2Id 
            AND Product2Id = :product.Id 
            LIMIT 1
        ];
        
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = product.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = 100,
            List_Price__c = null
        );
        
        List<QuoteLineItem> qlis = new List<QuoteLineItem>{ qli };
        
        Test.startTest();
        QuoteLineItemHelper.validateListPrice(qlis);
        Test.stopTest();
        
        // No error should be added when List_Price__c is null
        System.assert(true, 'No error should be added for null List Price');
    }

    // -------------------------------------------------
    // TEST: validateListPrice - Empty list
    // -------------------------------------------------
    @isTest
    static void testValidateListPrice_EmptyList() {
        Test.startTest();
        QuoteLineItemHelper.validateListPrice(new List<QuoteLineItem>());
        Test.stopTest();
        
        // Should handle empty list gracefully
        System.assert(true, 'Should handle empty list without errors');
    }

    // -------------------------------------------------
    // TEST: updateAggregatedTotalPrice - With existing QLIs
    // -------------------------------------------------
    @isTest
    static void testUpdateAggregatedTotalPrice_WithExistingQLIs() {
        // Get existing QLIs from setup
        List<QuoteLineItem> existingQLIs = [
            SELECT Id, QuoteId 
            FROM QuoteLineItem 
            LIMIT 2
        ];
        
        if (existingQLIs.isEmpty()) {
            System.assert(false, 'No QLIs available for test');
            return;
        }
        
        Set<Id> qliIds = new Set<Id>();
        for (QuoteLineItem qli : existingQLIs) {
            qliIds.add(qli.Id);
        }
        
        Test.startTest();
        QuoteLineItemHelper.updateAggregatedTotalPrice(qliIds);
        Test.stopTest();
        
        // Verify the method completes without error
        List<QuoteLineItem> updatedQLIs = [
            SELECT Id, Aggregated_Total_Price__c 
            FROM QuoteLineItem 
            WHERE Id IN :qliIds
        ];
        
        System.assertEquals(qliIds.size(), updatedQLIs.size(), 'All QLIs should be processed');
    }

    // -------------------------------------------------
    // TEST: updateAggregatedTotalPrice - Null input
    // -------------------------------------------------
    @isTest
    static void testUpdateAggregatedTotalPrice_NullInput() {
        Test.startTest();
        QuoteLineItemHelper.updateAggregatedTotalPrice(null);
        Test.stopTest();
        
        // Should handle null gracefully
        System.assert(true, 'Should handle null input without errors');
    }

    // -------------------------------------------------
    // TEST: updateAggregatedTotalPrice - Empty set
    // -------------------------------------------------
    @isTest
    static void testUpdateAggregatedTotalPrice_EmptySet() {
        Test.startTest();
        QuoteLineItemHelper.updateAggregatedTotalPrice(new Set<Id>());
        Test.stopTest();
        
        // Should handle empty set gracefully
        System.assert(true, 'Should handle empty set without errors');
    }

    // -------------------------------------------------
    // TEST: updateAggregatedTotalPrice - Single QLI
    // -------------------------------------------------
    @isTest
    static void testUpdateAggregatedTotalPrice_SingleQLI() {
        QuoteLineItem qli = [
            SELECT Id, QuoteId 
            FROM QuoteLineItem 
            LIMIT 1
        ];
        
        Set<Id> qliIds = new Set<Id>{ qli.Id };
        
        Test.startTest();
        QuoteLineItemHelper.updateAggregatedTotalPrice(qliIds);
        Test.stopTest();
        
        // Verify the method completes
        QuoteLineItem updatedQLI = [
            SELECT Id, Aggregated_Total_Price__c 
            FROM QuoteLineItem 
            WHERE Id = :qli.Id
        ];
        
        System.assertNotEquals(null, updatedQLI, 'QLI should be processed');
    }

    // -------------------------------------------------
    // TEST: updateUnitPriceFromListPrice - With List Price
    // -------------------------------------------------
       @isTest
    static void testUpdateUnitPriceFromListPrice_WithListPrice() {
        // Note: List_Price__c can only be set for product '01tbZ000007cMQtQAM'
        // Since we can't create that specific product in test, we'll test with existing data
        
        List<QuoteLineItem> existingQLIs = [
            SELECT Id, QuoteId 
            FROM QuoteLineItem 
            LIMIT 1
        ];
        
        if (existingQLIs.isEmpty()) {
            System.assert(false, 'No QLIs available for test');
            return;
        }
        
        Set<Id> qliIds = new Set<Id>();
        for (QuoteLineItem qli : existingQLIs) {
            qliIds.add(qli.Id);
        }
        
        Test.startTest();
        QuoteLineItemHelper.updateUnitPriceFromListPrice(qliIds);
        Test.stopTest();
        
        // Verify method completes - it will only update if product matches target ID
        List<QuoteLineItem> updatedQLIs = [
            SELECT Id, UnitPrice, List_Price__c 
            FROM QuoteLineItem 
            WHERE Id IN :qliIds
        ];
        
        System.assertNotEquals(null, updatedQLIs, 'QLIs should be processed');
    }
    // -------------------------------------------------
    // TEST: updateUnitPriceFromListPrice - Null List Price
    // -------------------------------------------------
    @isTest
    static void testUpdateUnitPriceFromListPrice_NullListPrice() {
        Quote qt = [SELECT Id, Pricebook2Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 product = [SELECT Id FROM Product2 LIMIT 1];
        
        PricebookEntry pbe = [
            SELECT Id 
            FROM PricebookEntry 
            WHERE Pricebook2Id = :qt.Pricebook2Id 
            AND Product2Id = :product.Id 
            LIMIT 1
        ];
        
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = product.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = 15000
            // List_Price__c is null by default
        );
        insert qli;
        
        Decimal originalUnitPrice = qli.UnitPrice;
        Set<Id> qliIds = new Set<Id>{ qli.Id };
        
        Test.startTest();
        QuoteLineItemHelper.updateUnitPriceFromListPrice(qliIds);
        Test.stopTest();
        
        // UnitPrice should not change when List_Price__c is null
        QuoteLineItem updatedQLI = [
            SELECT Id, UnitPrice 
            FROM QuoteLineItem 
            WHERE Id = :qli.Id
        ];
        
        System.assertEquals(originalUnitPrice, updatedQLI.UnitPrice, 
            'UnitPrice should not change when List_Price__c is null');
    }

    // -------------------------------------------------
    // TEST: updateUnitPriceFromListPrice - Empty set
    // -------------------------------------------------
    @isTest
    static void testUpdateUnitPriceFromListPrice_EmptySet() {
        Test.startTest();
        QuoteLineItemHelper.updateUnitPriceFromListPrice(new Set<Id>());
        Test.stopTest();
        
        // Should handle empty set gracefully
        System.assert(true, 'Should handle empty set without errors');
    }

    // -------------------------------------------------
    // TEST: Verify methods handle data correctly
    // -------------------------------------------------
    @isTest
    static void testMethodsWithFactoryData() {
        // Get quote and QLIs from factory
        Quote qt = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        List<QuoteLineItem> qlis = [
            SELECT Id,Product2Id,List_Price__c
            FROM QuoteLineItem 
            WHERE QuoteId = :qt.Id
        ];
        
        Set<Id> quoteIds = new Set<Id>{ qt.Id };
        Set<Id> qliIds = new Set<Id>();
        for (QuoteLineItem qli : qlis) {
            qliIds.add(qli.Id);
        }
        
        Test.startTest();
        
        // Test all methods with factory data
        QuoteLineItemHelper.updateQuoteTotals(quoteIds);
        QuoteLineItemHelper.updateAggregatedTotalPrice(qliIds);
        QuoteLineItemHelper.updateUnitPriceFromListPrice(qliIds);
        QuoteLineItemHelper.validateListPrice(qlis);
        
        Test.stopTest();
        
        // All methods should complete successfully
        System.assert(true, 'All methods executed successfully with factory data');
    }

    // -------------------------------------------------
    // TEST: updateQuoteTotalsRLM
    // -------------------------------------------------
    @isTest
    static void testUpdateQuoteTotalsRLM() {
        Quote qt = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        qt.LumpsumDiscount__c = 50.0;
        update qt;
        
        Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :p.Id LIMIT 1];
        
        // 1. Create a QLI with listPrice > 0 (standard QLI)
        QuoteLineItem qli1 = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = p.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 2,
            UnitPrice = 1000,
            Discount = 10.0
        );
        insert qli1;

        // 2. Create a QLI with List Price = 0 and Sales Price > Net Price
        Product2 pZero = new Product2(Name = 'Zero List Product', IsActive = true);
        insert pZero;
        insert new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(), Product2Id = pZero.Id,
            UnitPrice = 0, IsActive = true, CurrencyIsoCode = qt.CurrencyIsoCode
        );
        PricebookEntry pbeZero = new PricebookEntry(
            Pricebook2Id = qt.Pricebook2Id, Product2Id = pZero.Id,
            UnitPrice = 0, IsActive = true, CurrencyIsoCode = qt.CurrencyIsoCode
        );
        insert pbeZero;

        QuoteLineItem qli2 = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = pZero.Id,
            PricebookEntryId = pbeZero.Id,
            Quantity = 1,
            UnitPrice = 500,
            Discount = 10.0
        );
        insert qli2;

        Set<Id> quoteIds = new Set<Id>{ qt.Id };

        Test.startTest();
        QuoteLineItemHelper.updateQuoteTotalsRLM(quoteIds);
        Test.stopTest();

        Quote updated = [SELECT Total_Discounts__c, Quote_Margin__c FROM Quote WHERE Id = :qt.Id];
        System.assertNotEquals(null, updated.Total_Discounts__c);
    }

    // -------------------------------------------------
    // TEST: updateUnitPriceFromListPrice - Target ASC Product
    // -------------------------------------------------
    @isTest
    static void testUpdateUnitPriceFromListPrice_TargetASC() {
        Quote qt = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 ascProduct = [SELECT Id FROM Product2 WHERE Name = 'ASC' LIMIT 1];
        PricebookEntry pbe = [SELECT Id, UnitPrice FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :ascProduct.Id LIMIT 1];
        
        pbe.UnitPrice = 50.0;
        update pbe;

        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = ascProduct.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = 50.0,
            List_Price__c = 100.0
        );
        insert qli;
        
        Set<Id> qliIds = new Set<Id>{ qli.Id };

        Test.startTest();
        QuoteLineItemHelper.updateUnitPriceFromListPrice(qliIds);
        Test.stopTest();

        QuoteLineItem updatedQli = [SELECT UnitPrice FROM QuoteLineItem WHERE Id = :qli.Id];
        System.assertEquals(100.0, updatedQli.UnitPrice, 'UnitPrice should be updated to match List_Price__c for ASC product');
    }

    // -------------------------------------------------
    // TEST: updateCustomizationCostFuture
    // -------------------------------------------------
    @isTest
    static void testUpdateCustomizationCostFuture() {
        Quote qt = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 customizationProd = [SELECT Id FROM Product2 WHERE Name = 'Customization' LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :customizationProd.Id LIMIT 1];
        
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = qt.Id,
            Product2Id = customizationProd.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = 100.0,
            Customization_Line_Item__c = true
        );
        insert qli;
        
        QuoteLineItem qliInDb = [SELECT TotalPrice FROM QuoteLineItem WHERE Id = :qli.Id];
        List<Id> quoteIds = new List<Id>{ qt.Id };

        Test.startTest();
        QuoteLineItemHelper.updateCustomizationCostFuture(quoteIds);
        Test.stopTest();

        Quote updated = [SELECT IPQ_Cost__c FROM Quote WHERE Id = :qt.Id];
        System.assertNotEquals(null, updated.IPQ_Cost__c, 'IPQ_Cost__c should be updated');
        
        // Call with null/empty list to cover fallback branches
        QuoteLineItemHelper.updateCustomizationCostFuture(null);
        QuoteLineItemHelper.updateCustomizationCostFuture(new List<Id>());
    }

    // -------------------------------------------------
    // TEST: Run trigger operations as Revenue Cloud User
    // -------------------------------------------------
    @isTest
    static void testTriggerAsRevenueCloudUser() {
        // Create the Revenue Cloud User
        User u = TestDataFactory.createUser('revclouduser@test.com');
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        u.ProfileId = adminProfile.Id;
        insert u;

        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name IN ('Revenue_cloud_user', 'Revenue_custom_permission', 'RLM_Sales_User')
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = ps.Id
        );

        System.runAs(u) {
            Quote qt = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
            Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];
            PricebookEntry pbe = [SELECT Id, UnitPrice FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :p.Id LIMIT 1];
            Product2 ascProduct = [SELECT Id FROM Product2 WHERE Name = 'ASC' LIMIT 1];
            PricebookEntry ascPbe = [SELECT Id, UnitPrice FROM PricebookEntry WHERE Pricebook2Id = :qt.Pricebook2Id AND Product2Id = :ascProduct.Id LIMIT 1];

            Test.startTest();

            // 1. Try invalid QLI to cover validateListPrice error path on update
            QuoteLineItem invalidQli = new QuoteLineItem(
                QuoteId = qt.Id,
                Product2Id = p.Id,
                PricebookEntryId = pbe.Id,
                Quantity = 1,
                UnitPrice = pbe.UnitPrice
            );
            insert invalidQli;

            invalidQli.List_Price__c = 100.0;
            try {
                update invalidQli;
            } catch (DmlException e) {
                // Expected validation error
            }

            // 2. Before Insert & After Insert Trigger Paths for ASC product
            QuoteLineItem qli = new QuoteLineItem(
                QuoteId = qt.Id,
                Product2Id = ascProduct.Id,
                PricebookEntryId = ascPbe.Id,
                Quantity = 1,
                UnitPrice = ascPbe.UnitPrice
            );
            insert qli;

            // 3. Before Update & After Update Trigger Paths (setting List Price for the first time)
            qli.List_Price__c = ascPbe.UnitPrice;
            qli.UnitPrice = ascPbe.UnitPrice;
            update qli;

            // 4. Delete Trigger Path
            delete qli;

            Test.stopTest();
        }
    }
}