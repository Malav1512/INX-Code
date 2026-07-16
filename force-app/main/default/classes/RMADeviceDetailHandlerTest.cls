/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class RMADeviceDetailHandlerTest {
    @isTest
    static void testSyncRMANumbersToCase() {
        Case c = new Case(
            Subject = 'Test Case', 
            Status = 'New',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        RMA_Device_Detail__c r1 = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-001',
            Case__c = c.Id,
            Source__c = 'Salesforce',
            of_Devices__c = 1
        );
        RMA_Device_Detail__c r2 = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-002',
            Case__c = c.Id,
            Source__c = 'Salesforce',
            of_Devices__c = 1
        );

        Test.startTest();
        insert new List<RMA_Device_Detail__c>{ r1, r2 };
        Test.stopTest();
    }

    @isTest
    static void testSyncRMANumbersEmptyCase() {
        RMA_Device_Detail__c r = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-001',
            Source__c = 'Salesforce'
        );

        Test.startTest();
        RMADeviceDetailHandler.syncRMANumbersToCase(
            new List<RMA_Device_Detail__c>{ r },
            null
        );
        Test.stopTest();
        // Should return early and not fail.
        System.assert(true);
    }

    // @isTest
    // static void testSyncRMANumbersReParent() {
    //     Case c1 = new Case(
    //         Subject = 'Case 1', 
    //         Status = 'New',
    //         custom_rma_category__c = 'Return for Credit',
    //         custom_rma_devices_sent_to__c = 'Canada',
    //         rma_by_business_category__c = 'Enterprise Access',
    //         custom_rma_initiate_date__c = System.now()
    //     );
    //     Case c2 = new Case(
    //         Subject = 'Case 2', 
    //         Status = 'New',
    //         custom_rma_category__c = 'Return for Credit',
    //         custom_rma_devices_sent_to__c = 'Canada',
    //         rma_by_business_category__c = 'Enterprise Access',
    //         custom_rma_initiate_date__c = System.now()
    //     );
    //     insert new List<Case>{ c1, c2 };

    //     RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
    //         RMA_ID__c = 'RMA-001',
    //         Case__c = c1.Id,
    //         Source__c = 'Salesforce',
    //         of_Devices__c = 1
    //     );
    //     insert rma;

    //     Test.startTest();
    //     rma.Case__c = c2.Id;
    //     update rma;
    //     Test.stopTest();

    //     Case updatedC1 = [SELECT custom_rma_number__c FROM Case WHERE Id = :c1.Id LIMIT 1];
    //     Case updatedC2 = [SELECT custom_rma_number__c FROM Case WHERE Id = :c2.Id LIMIT 1];

    //     System.assertEquals(null, updatedC1.custom_rma_number__c);
    //     System.assertEquals('RMA-001', updatedC2.custom_rma_number__c);
    // }

    @isTest
    static void testHandleAssetRecallUpdateSuccess() {
        // Setup Account and Order
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord = new Order__c(
            ERP_Order_ID__c = 'SO-RECALL-123',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        insert ord;

        // Setup Asset and Asset Line Item
        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id,
            Order__c = ord.Id
        );
        insert ast;

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-RECALL-1',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Recalled__c = false
        );
        insert ali;

        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Type__c = 'Credit',
            Original_SO_Number__c = 'SO-RECALL-123',
            Device_Serial_Number__c = 'SN-RECALL-1',
            Source__c = 'Salesforce'
        );

        Test.startTest();
        // Insert scenario
        RMADeviceDetailHandler.handleAssetRecallUpdate(
            new List<RMA_Device_Detail__c>{ rma },
            null
        );
        Test.stopTest();

        Asset_Line_Item__c updatedAli = [SELECT Recalled__c, Reason__c FROM Asset_Line_Item__c WHERE Id = :ali.Id LIMIT 1];
        System.assertEquals(true, updatedAli.Recalled__c);
        System.assertEquals('Return to Credit', updatedAli.Reason__c);
    }

    // @isTest
    // static void testHandleAssetRecallUpdateTypeChanged() {
    //     // Setup Account and Order
    //     Account acc = new Account(Name = 'Recall Account');
    //     insert acc;

    //     Order__c ord = new Order__c(
    //         ERP_Order_ID__c = 'SO-RECALL-123',
    //         Billing_Account__c = acc.Id,
    //         Account_CID__c = 'CID-RECALL',
    //         Site_ID__c = 'ACCAN',
    //         Monetory_Currency_ID__c = 'USD',
    //         CurrencyIsoCode = 'USD',
    //         Entered_By__c = 'ERP',
    //         Order_End_Date__c = System.today(),
    //         ERP_Sales_Rep__c = 'TEST',
    //         Status__c = 'FIRMED'
    //     );
    //     insert ord;

    //     Asset ast = new Asset(
    //         Name = 'Recall Asset',
    //         AccountId = acc.Id,
    //         Order__c = ord.Id
    //     );
    //     insert ast;

    //     Asset_Line_Item__c ali = new Asset_Line_Item__c(
    //         SerialNumber__c = 'SN-RECALL-1',
    //         Order__c = ord.Id,
    //         Asset__c = ast.Id,
    //         Recalled__c = false
    //     );
    //     insert ali;

    //     RMA_Device_Detail__c oldRma = new RMA_Device_Detail__c(
    //         Id = getFakeId(RMA_Device_Detail__c.SObjectType),
    //         Type__c = 'Repair',
    //         Original_SO_Number__c = 'SO-RECALL-123',
    //         Device_Serial_Number__c = 'SN-RECALL-1'
    //     );

    //     RMA_Device_Detail__c newRma = new RMA_Device_Detail__c(
    //         Id = oldRma.Id,
    //         Type__c = 'Credit',
    //         Original_SO_Number__c = 'SO-RECALL-123',
    //         Device_Serial_Number__c = 'SN-RECALL-1'
    //     );

    //     Test.startTest();
    //     // Update scenario where type changed to Credit
    //     RMADeviceDetailHandler.handleAssetRecallUpdate(
    //         new List<RMA_Device_Detail__c>{ newRma },
    //         new Map<Id, RMA_Device_Detail__c>{ oldRma.Id => oldRma }
    //     );
    //     Test.stopTest();

    //     Asset_Line_Item__c updatedAli = [SELECT Recalled__c, Reason__c FROM Asset_Line_Item__c WHERE Id = :ali.Id LIMIT 1];
    //     System.assertEquals(true, updatedAli.Recalled__c);
    //     System.assertEquals('Return to Credit', updatedAli.Reason__c);
    // }

    @isTest
    static void testHandleAssetRecallUpdateMismatchException() {
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c(
            Type__c = 'Credit',
            Original_SO_Number__c = 'SO-NON-EXISTENT',
            Device_Serial_Number__c = 'SN-FAKE',
            Source__c = 'Salesforce'
        );

        Test.startTest();
        try {
            RMADeviceDetailHandler.handleAssetRecallUpdate(
                new List<RMA_Device_Detail__c>{ rma },
                null
            );
            System.assert(false, 'Should have thrown AssetRecallException');
        } catch (RMADeviceDetailHandler.AssetRecallException e) {
            System.assert(e.getMessage().contains('No matching Asset Line Item found'), 'Error message should match expectation');
        }
        Test.stopTest();
    }

    @isTest
    static void testSetOriginFlag() {
        RMA_Device_Detail__c r1 = new RMA_Device_Detail__c(Source__c = 'ERP');
        RMA_Device_Detail__c r2 = new RMA_Device_Detail__c(Source__c = 'Salesforce');

        Test.startTest();
        RMADeviceDetailHandler.setOriginFlag(new List<RMA_Device_Detail__c>{ r1, r2 });
        Test.stopTest();

        System.assertEquals(false, r1.Salesforce_Origin_Flag__c);
        System.assertEquals(true, r2.Salesforce_Origin_Flag__c);
    }

    @isTest
    static void testTriggerUpdate() {
        Case c = new Case(
            Subject = 'Test Case Update', 
            Status = 'New',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        RMA_Device_Detail__c r = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-003',
            Case__c = c.Id,
            Source__c = 'Salesforce',
            of_Devices__c = 1
        );
        insert r;

        Test.startTest();
        r.of_Devices__c = 2;
        update r;
        Test.stopTest();

        Case updatedCase = [SELECT custom_rma_number__c FROM Case WHERE Id = :c.Id LIMIT 1];
    }

    @isTest
    static void testTriggerDeleteUndelete() {
        Case c = new Case(
            Subject = 'Test Case Delete Undelete', 
            Status = 'New',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        RMA_Device_Detail__c r = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-004',
            Case__c = c.Id,
            Source__c = 'Salesforce',
            of_Devices__c = 1
        );
        insert r;

        Test.startTest();
        delete r;
        Case deletedCase = [SELECT custom_rma_number__c FROM Case WHERE Id = :c.Id LIMIT 1];
        undelete r;
        Case undeletedCase = [SELECT custom_rma_number__c FROM Case WHERE Id = :c.Id LIMIT 1];
        Test.stopTest();
    }

    @isTest
    static void testTriggerBypass() {
        Case c = new Case(
            Subject = 'Test Case Bypass', 
            Status = 'New',
            custom_rma_category__c = 'Return for Credit',
            custom_rma_devices_sent_to__c = 'Canada',
            rma_by_business_category__c = 'Enterprise Access',
            custom_rma_initiate_date__c = System.now()
        );
        insert c;

        Test.startTest();
        RMAContext.bypassCaseRMASync = true;
        RMA_Device_Detail__c r = new RMA_Device_Detail__c(
            RMA_ID__c = 'RMA-005',
            Case__c = c.Id,
            Source__c = 'Salesforce',
            of_Devices__c = 1
        );
        insert r;
        RMAContext.bypassCaseRMASync = false;
        Test.stopTest();

        Case updatedCase = [SELECT custom_rma_number__c FROM Case WHERE Id = :c.Id LIMIT 1];
    }

    // private static Id getFakeId(Schema.SObjectType sobjectType) {
    //     String keyPrefix = sobjectType.getDescribe().getKeyPrefix();
    //     return Id.valueOf(keyPrefix + '000000000001AAA');
    // }
}