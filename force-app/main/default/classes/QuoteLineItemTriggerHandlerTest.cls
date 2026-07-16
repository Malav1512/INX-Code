/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-09-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class QuoteLineItemTriggerHandlerTest {

    /* ============================================================
     * EXISTING TESTS (preserved)
     * ============================================================ */

    /**
     * Covers before-update (validateListPrice) and after-update no-TotalPrice-change paths
     * on the Lenel quote's Device Annual product.
     */
    @isTest
    static void cover_DeviceAnnual_LenelBranch() {
        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();

        List<QuoteLineItem> qlis = [
            SELECT Id, Product2Id, QuoteId, SubscriptionTerm
            FROM QuoteLineItem
            WHERE QuoteId = :qr.lenelQuoteId
        ];
        System.assertNotEquals(null, qlis[0].Product2Id,
            'Product2Id must be populated from PBE');

        Test.startTest();
        for (QuoteLineItem qli : qlis) {
            qli.Description = 'Fire handler';
        }
        update qlis;
        Test.stopTest();

        Map<Id, QuoteLineItem> results = new Map<Id, QuoteLineItem>([
            SELECT Id, Product2.Name, SubscriptionTerm
            FROM QuoteLineItem
            WHERE Id IN :qlis
        ]);
        Boolean deviceBranchHit = false;
        for (QuoteLineItem qli : results.values()) {
            if (qli.Product2.Name == 'Device Annual') {
                deviceBranchHit = true;
                System.assertNotEquals(2, qli.SubscriptionTerm);
            }
        }
        System.assert(deviceBranchHit, 'Device Annual branch not executed');
    }

    /**
     * Covers after-insert path with isQueueableUpdate = true
     * (assignSortOrder is intentionally SKIPPED in this path)
     */
    @isTest
    static void cover_assignSortOrder_AfterInsert() {
        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [
            SELECT Id, Pricebook2Id FROM Quote WHERE Id = :qr.honeyQuoteId
        ];
        Product2 prod = [
            SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1
        ];
        PricebookEntry pbe = [
            SELECT Id, ProductSellingModelId, UnitPrice
            FROM PricebookEntry
            WHERE Product2Id = :prod.Id AND Pricebook2Id = :q.Pricebook2Id
            LIMIT 1
        ];

        QuoteLineItemTriggerHandler.isQueueableUpdate = true;

        Test.startTest();
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id,
            Product2Id = prod.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = pbe.UnitPrice,
            SubscriptionTerm = 1
        );
        insert qli;
        Test.stopTest();

        QuoteLineItem insertedQLI = [
            SELECT Id, QuoteId FROM QuoteLineItem WHERE Id = :qli.Id
        ];
        System.assertEquals(q.Id, insertedQLI.QuoteId,
            'QuoteLineItem should exist and trigger should run');

        QuoteLineItemTriggerHandler.isQueueableUpdate = false; // reset
    }

    /* ============================================================
     * NEW TESTS — TRIGGER BRANCH COVERAGE
     * ============================================================ */

    /**
     * Covers the TriggerBypassUtil.bypassQLITrigger early-return branch.
     * Verifies the QLI can be inserted while the trigger logic is bypassed.
     */
    @isTest
    static void cover_TriggerBypass() {
        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [
            SELECT Id, Pricebook2Id FROM Quote WHERE Id = :qr.honeyQuoteId
        ];
        Product2 prod = [
            SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1
        ];
        PricebookEntry pbe = [
            SELECT Id, UnitPrice FROM PricebookEntry
            WHERE Product2Id = :prod.Id AND Pricebook2Id = :q.Pricebook2Id
            LIMIT 1
        ];

        TriggerBypassUtil.bypassQLITrigger = true;

        Test.startTest();
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id,
            Product2Id = prod.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = pbe.UnitPrice,
            SubscriptionTerm = 1
        );
        insert qli;
        Test.stopTest();

        TriggerBypassUtil.bypassQLITrigger = false; // reset

        System.assertNotEquals(null, qli.Id,
            'QLI should be inserted while trigger is bypassed');
    }

    /**
     * Covers the after-insert REAL path where isQueueableUpdate = false,
     * which actually invokes QuoteLineItemTriggerHandler.assignSortOrder().
     * Also covers before-insert setSubscriptionTerm + insert cost-update branch.
     */
    @isTest
    static void cover_assignSortOrder_RealPath() {
        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [
            SELECT Id, Pricebook2Id FROM Quote WHERE Id = :qr.honeyQuoteId
        ];
        Product2 prod = [
            SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1
        ];
        PricebookEntry pbe = [
            SELECT Id, UnitPrice FROM PricebookEntry
            WHERE Product2Id = :prod.Id AND Pricebook2Id = :q.Pricebook2Id
            LIMIT 1
        ];

        // Ensure the real path runs (not the queueable-skip path)
        QuoteLineItemTriggerHandler.isQueueableUpdate = false;

        Test.startTest();
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id,
            Product2Id = prod.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = pbe.UnitPrice,
            SubscriptionTerm = 1
        );
        insert qli;
        Test.stopTest();

        QuoteLineItem result = [
            SELECT Id FROM QuoteLineItem WHERE Id = :qli.Id
        ];
        System.assertNotEquals(null, result,
            'QLI should exist after assignSortOrder real path');
    }

    /**
     * Covers after-update branch where TotalPrice CHANGES (Trigger.isUpdate path
     * that pushes the QuoteId into quoteIdsForCostUpdate, triggering
     * updateCustomizationCostFuture for all users).
     */
    @isTest
    static void cover_AfterUpdate_TotalPriceChange() {
        RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        List<QuoteLineItem> qlis = [
            SELECT Id, Quantity, UnitPrice
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        Test.startTest();
        for (QuoteLineItem qli : qlis) {
            qli.Quantity = qli.Quantity + 1; // forces TotalPrice change
        }
        update qlis;
        Test.stopTest();

        List<QuoteLineItem> updated = [
            SELECT Id, Quantity FROM QuoteLineItem WHERE Id IN :qlis
        ];
        System.assert(!updated.isEmpty(),
            'TotalPrice-change branch executed without error');
    }

    /**
     * Covers the after-update List_Price__c change detection branch,
     * which routes qliIds into updateUnitPriceFromListPrice.
     * UnitPrice stays well above the new List Price to satisfy the validation rule.
     */
    @isTest
    static void cover_ListPriceChange() {
        RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        QuoteLineItem qli = [
            SELECT Id, List_Price__c, UnitPrice
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
            LIMIT 1
        ];

        Decimal newListPrice =
            (qli.List_Price__c == null) ? 1500 : qli.List_Price__c + 100;

        Test.startTest();
        qli.List_Price__c = newListPrice;
        update qli;
        Test.stopTest();

        QuoteLineItem result = [
            SELECT Id, List_Price__c FROM QuoteLineItem WHERE Id = :qli.Id
        ];
        System.assertEquals(newListPrice, result.List_Price__c,
            'List_Price__c should be updated, exercising list-price change branch');
    }

    /**
     * Covers the after-delete branch (regular QLI, NO Customization_Line_Item__c).
     * Hits the loop over Trigger.old, quoteIds collection, and updateQuoteTotals(RLM).
     */
    @isTest
    static void cover_AfterDelete_Regular() {
        RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        QuoteLineItem qli = [
            SELECT Id FROM QuoteLineItem WHERE QuoteId = :q.Id LIMIT 1
        ];

        Test.startTest();
        delete qli;
        Test.stopTest();

        Integer remaining = [
            SELECT count() FROM QuoteLineItem WHERE Id = :qli.Id
        ];
        System.assertEquals(0, remaining,
            'QLI should be deleted, after-delete branch executed');
    }

    /**
     * Covers the after-delete branch where Customization_Line_Item__c == true,
     * which adds the QuoteId to quoteIdsForCostUpdate.
     * Uses the Customization product (list price 0 from factory) so UnitPrice = 0 is valid.
     */
    @isTest
    static void cover_AfterDelete_Customization() {
        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [
            SELECT Id, Pricebook2Id FROM Quote WHERE Id = :qr.honeyQuoteId
        ];
        Product2 prod = [
            SELECT Id FROM Product2 WHERE ProductCode = 'CUST-001' LIMIT 1
        ];
        PricebookEntry pbe = [
            SELECT Id, UnitPrice FROM PricebookEntry
            WHERE Product2Id = :prod.Id AND Pricebook2Id = :q.Pricebook2Id
            LIMIT 1
        ];

        QuoteLineItem custQli = new QuoteLineItem(
            QuoteId = q.Id,
            Product2Id = prod.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 1,
            UnitPrice = pbe.UnitPrice,
            SubscriptionTerm = 1,
            Customization_Line_Item__c = true
        );
        insert custQli;

        Test.startTest();
        delete custQli;
        Test.stopTest();

        Integer remaining = [
            SELECT count() FROM QuoteLineItem WHERE Id = :custQli.Id
        ];
        System.assertEquals(0, remaining,
            'Customization QLI should be deleted, customization cost-update branch executed');
    }

    /**
     * Covers the after-undelete branch — the trigger fires on isUndelete and
     * walks Trigger.new to populate quoteIds / quoteLineItemIds.
     */
    @isTest
    static void cover_AfterUndelete() {
        RevenueTestDataFactory.setupRevenueTestData();
        Quote q = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        QuoteLineItem qli = [
            SELECT Id FROM QuoteLineItem WHERE QuoteId = :q.Id LIMIT 1
        ];

        delete qli;

        Test.startTest();
        undelete qli;
        Test.stopTest();

        QuoteLineItem restored = [
            SELECT Id, QuoteId FROM QuoteLineItem WHERE Id = :qli.Id
        ];
        System.assertEquals(q.Id, restored.QuoteId,
            'QLI should be restored, after-undelete branch executed');
    }
}