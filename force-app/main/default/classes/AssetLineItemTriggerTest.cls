@isTest
public class AssetLineItemTriggerTest {

    public class LMSMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"success": true, "accessToken": "mock_token", "data": {"LMS_EndUserId": "9999", "contacts": []}}');
            return res;
        }
    }

    @isTest
    static void testAssetLineItemInsert() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account customerAcc = new Account(
            Name = 'Customer Account AssetTest',
            LMS_Status__c = 'Approved'
        );
        insert customerAcc;
        LMSEndUserHandler.isSyncing = false;

        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = customerAcc.Id
        );
        insert ast;

        Test.startTest();
        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            End_User_Account__c = customerAcc.Id,
            SerialNumber__c = 'SN12345',
            Asset__c = ast.Id
        );
        insert ali;
        Test.stopTest();

        System.assertNotEquals(null, ali.Id, 'Asset Line Item should be successfully inserted');
    }

    @isTest
    static void testAssetLineItemUpdate() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account customerAcc = new Account(
            Name = 'Customer Account AssetTest',
            LMS_Status__c = 'Approved'
        );
        insert customerAcc;
        LMSEndUserHandler.isSyncing = false;

        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = customerAcc.Id
        );
        insert ast;

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            End_User_Account__c = customerAcc.Id,
            SerialNumber__c = 'SN12345',
            Asset__c = ast.Id
        );
        insert ali;

        Test.startTest();
        ali.SerialNumber__c = 'SN54321';
        update ali;
        Test.stopTest();

        System.assertNotEquals(null, ali.Id, 'Asset Line Item should be successfully updated');
    }

    @isTest
    static void testAssetLineItemDelete() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account customerAcc = new Account(
            Name = 'Customer Account AssetTest',
            LMS_Status__c = 'Approved'
        );
        insert customerAcc;
        LMSEndUserHandler.isSyncing = false;

        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = customerAcc.Id
        );
        insert ast;

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            End_User_Account__c = customerAcc.Id,
            SerialNumber__c = 'SN12345',
            Asset__c = ast.Id
        );
        insert ali;

        Test.startTest();
        delete ali;
        Test.stopTest();

        List<Asset_Line_Item__c> remaining = [SELECT Id FROM Asset_Line_Item__c WHERE Id = :ali.Id];
        System.assertEquals(0, remaining.size(), 'Asset Line Item should be deleted');
    }

    @isTest
    static void testAssetLineItemUndelete() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account customerAcc = new Account(
            Name = 'Customer Account AssetTest',
            LMS_Status__c = 'Approved'
        );
        insert customerAcc;
        LMSEndUserHandler.isSyncing = false;

        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = customerAcc.Id
        );
        insert ast;

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            End_User_Account__c = customerAcc.Id,
            SerialNumber__c = 'SN12345',
            Asset__c = ast.Id
        );
        insert ali;
        delete ali;

        Test.startTest();
        undelete ali;
        Test.stopTest();

        List<Asset_Line_Item__c> remaining = [SELECT Id FROM Asset_Line_Item__c WHERE Id = :ali.Id];
        System.assertEquals(1, remaining.size(), 'Asset Line Item should be undeleted');
    }
}