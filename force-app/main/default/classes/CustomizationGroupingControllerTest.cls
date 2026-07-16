/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 05-25-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
// @isTest
// public with sharing class CustomizationGroupingControllerTest {

//     public CustomizationGroupingControllerTest() {}

//     @TestSetup
//     static void setupData() {

//         // 🔹 Create base data using your factory
//         RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();
//         Id quoteId = qr.honeyQuoteId;

//         // 🔹 Insert Customization Line Items (ONLY writable fields)
//         List<Customization_Line_Item__c> cliList = new List<Customization_Line_Item__c>();

//         cliList.add(new Customization_Line_Item__c(
//             Quote__c = quoteId,
//             Proposal__c = 'Proposal A',
//             Description__c = 'Item 1'
//         ));

//         cliList.add(new Customization_Line_Item__c(
//             Quote__c = quoteId,
//             Proposal__c = 'Proposal B',
//             Description__c = 'Item 2'
//         ));

//         cliList.add(new Customization_Line_Item__c(
//             Quote__c = quoteId,
//             Proposal__c = 'Proposal C',
//             Description__c = 'Item 3'
//         ));

//         insert cliList;
//     }

//     // ✅ Test default (Efforts view)
//     @isTest
//     static void testGrouping_DefaultView() {

//         Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

//         Test.startTest();

//         CustomizationGroupingController ctrl = new CustomizationGroupingController();
//         ctrl.internalQuoteId = quoteId; // triggers loadData()

//         Test.stopTest();

//         System.assertNotEquals(null, ctrl.groupedData, 'Grouped data should not be null');
//         System.assert(ctrl.groupedData.size() > 0, 'Groups should be created');

//         for (CustomizationGroupingController.ProposalGroup grp : ctrl.groupedData) {
//             System.assertNotEquals(null, grp.proposal, 'Proposal should not be null');
//             System.assertNotEquals(null, grp.items, 'Items should not be null');
//             System.assert(grp.items.size() > 0, 'Each group should have items');

//             // Since totals are formula-based → just validate calculated
//             System.assertNotEquals(null, grp.total, 'Total should be calculated');
//         }
//     }

//     // ✅ Test Rates View (re-trigger loadData)
//     @isTest
//     static void testGrouping_RatesView() {

//         Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

//         Test.startTest();

//         CustomizationGroupingController ctrl = new CustomizationGroupingController();
//         ctrl.internalQuoteId = quoteId;
//         ctrl.isRatesView = true; // triggers reload

//         Test.stopTest();

//         System.assertNotEquals(null, ctrl.groupedData, 'Grouped data should not be null');

//         for (CustomizationGroupingController.ProposalGroup grp : ctrl.groupedData) {
//             System.assertNotEquals(null, grp.total, 'Total should be calculated in rates view');
//         }
//     }

//     // ✅ Test currency symbol logic
//     @isTest
//     static void testCurrencySymbol() {

//         Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

//         CustomizationGroupingController ctrl = new CustomizationGroupingController();
//         ctrl.internalQuoteId = quoteId;

//         System.assertNotEquals(null, ctrl.currencyCode, 'Currency code should be populated');
//         System.assertNotEquals(null, ctrl.currencySymbol, 'Currency symbol should not be null');

//         // Based on your logic → INR/USD/CAD → $
//         if (ctrl.currencyCode == 'INR' || ctrl.currencyCode == 'USD' || ctrl.currencyCode == 'CAD') {
//             System.assertEquals('$', ctrl.currencySymbol);
//         }
//     }

//     // ✅ Test no Quote scenario (edge case)
//     @isTest
//     static void testNoQuoteId() {

//         CustomizationGroupingController ctrl = new CustomizationGroupingController();

//         Test.startTest();
//         // No quoteId set → should not crash
//         Test.stopTest();

//         System.assertEquals(null, ctrl.groupedData, 'Grouped data should be null when no quoteId');
//     }
// }

@isTest
public with sharing class CustomizationGroupingControllerTest {

    public CustomizationGroupingControllerTest() {}

    @TestSetup
    static void setupData() {

        // 🔹 Create base data using your factory
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();
        Id quoteId = qr.honeyQuoteId;

        // ✅ CORRECT picklist fetch (NO extra getDescribe)
        List<Schema.PicklistEntry> pickVals =
            Schema.SObjectType.Customization_Line_Item__c
                .fields.Proposal__c
                // .getDescribe()
                .getPicklistValues();

        // Safe value assignment
        String proposal1 = pickVals.isEmpty() ? null : pickVals[0].getValue();
        String proposal2 = pickVals.size() > 1 ? pickVals[1].getValue() : proposal1;
        String proposal3 = pickVals.size() > 2 ? pickVals[2].getValue() : proposal1;

        List<Customization_Line_Item__c> cliList = new List<Customization_Line_Item__c>();

        cliList.add(new Customization_Line_Item__c(
            Quote__c = quoteId,
            Proposal__c = proposal1,
           Description__c = 'Item 1'
        ));

        cliList.add(new Customization_Line_Item__c(
            Quote__c = quoteId,
            Proposal__c = proposal2,
            Description__c = 'Item 2'
        ));

        cliList.add(new Customization_Line_Item__c(
            Quote__c = quoteId,
            Proposal__c = proposal3,
           Description__c = 'Item 3'
        ));

        insert cliList;
    }

    // ✅ Test default grouping
    @isTest
    static void testGrouping_DefaultView() {

        Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

        Test.startTest();

        CustomizationGroupingController ctrl = new CustomizationGroupingController();
        ctrl.internalQuoteId = quoteId;

        Test.stopTest();

        System.assertNotEquals(null, ctrl.groupedData);
        System.assert(ctrl.groupedData.size() > 0);

        for (CustomizationGroupingController.ProposalGroup grp : ctrl.groupedData) {
            System.assertNotEquals(null, grp.proposal);
            System.assertNotEquals(null, grp.items);
            System.assert(grp.items.size() > 0);
            System.assertNotEquals(null, grp.total);
        }
    }

    // ✅ Test rates view
    @isTest
    static void testGrouping_RatesView() {

        Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

        Test.startTest();

        CustomizationGroupingController ctrl = new CustomizationGroupingController();
        ctrl.internalQuoteId = quoteId;
        ctrl.isRatesView = true;

        Test.stopTest();

        System.assertNotEquals(null, ctrl.groupedData);

        for (CustomizationGroupingController.ProposalGroup grp : ctrl.groupedData) {
            System.assertNotEquals(null, grp.total);
        }
    }

    // ✅ Test currency logic
    @isTest
    static void testCurrencySymbol() {

        Id quoteId = [SELECT Id FROM Quote LIMIT 1].Id;

        CustomizationGroupingController ctrl = new CustomizationGroupingController();
        ctrl.internalQuoteId = quoteId;

        System.assertNotEquals(null, ctrl.currencyCode);
        System.assertNotEquals(null, ctrl.currencySymbol);

        if (ctrl.currencyCode == 'INR' ||
            ctrl.currencyCode == 'USD' ||
            ctrl.currencyCode == 'CAD') {

            System.assertEquals('$', ctrl.currencySymbol);
        }
    }

    // ✅ Edge case
    @isTest
    static void testNoQuoteId() {

        CustomizationGroupingController ctrl = new CustomizationGroupingController();

        Test.startTest();
        Test.stopTest();

        System.assertEquals(null, ctrl.groupedData);
    }
}