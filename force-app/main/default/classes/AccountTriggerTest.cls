@isTest
public class AccountTriggerTest {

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
    static void testAccountInsertAndNotifications() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());
        
        // Setup Partner Account and Contact
        Account partnerAcc = new Account(Name = 'Test Partner Account');
        Database.DmlOptions dmlOpt = new Database.DmlOptions();
        dmlOpt.DuplicateRuleHeader.allowSave = true;
        Database.insert(partnerAcc, dmlOpt);
        partnerAcc.IsPartner = true;
        update partnerAcc;

        Contact con = new Contact(LastName = 'PartnerContact', AccountId = partnerAcc.Id, Email = 'partnercon@example.com');
        insert con;

        // Query profile for partner community
        Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];
        
        User portalUser = new User(
            Alias = 'parttst',
            Email = 'partnercon@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PartnerLastName',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = communityProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'partneruser' + DateTime.now().getTime() + '@example.com',
            ContactId = con.Id
        );
        insert portalUser;

        System.runAs(portalUser) {
            Test.startTest();

            // Insert Customer Account with parent partner account
            Account customerAcc = new Account(
                Name = 'Test Customer Account',
                ParentId = partnerAcc.Id,
                LMS_Status__c = 'Pending Review'
            );
            Database.insert(customerAcc, dmlOpt);

            // Verify notifications on insert
            List<Portal_Notification__c> notifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE Target_Record_Id__c = :customerAcc.Id
            ];
            System.assert(!notifs.isEmpty(), 'Portal notifications should be created on Account insert.');

            // Update to Approved (covers update notifications)
            customerAcc.LMS_Status__c = 'Approved';
            update customerAcc;

            // Create another Account and update to Rejected (covers rejection notifications)
            Account customerAcc2 = new Account(
                Name = 'Test Customer Account 2',
                ParentId = partnerAcc.Id,
                LMS_Status__c = 'Pending Review'
            );
            Database.insert(customerAcc2, dmlOpt);

            customerAcc2.LMS_Status__c = 'Rejected';
            customerAcc2.Rejection_Comments__c = 'Invalid details';
            update customerAcc2;

            Test.stopTest();
        }
    }

    @isTest
    static void testAccountInsertApproved() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        Account acc = new Account(
            Name = 'Test Approved Customer',
            LMS_Status__c = 'Approved'
        );

        Test.startTest();
        insert acc;
        Test.stopTest();

        // Verify account inserted successfully
        System.assertNotEquals(null, acc.Id, 'Account should be inserted successfully.');
    }

    @isTest
    static void testAccountUpdateApprovalAndRejection() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        // Create Account
        Account acc = new Account(
            Name = 'Test Update Account',
            LMS_Status__c = 'Pending Review'
        );
        insert acc;

        Test.startTest();
        // Update to Approved
        acc.LMS_Status__c = 'Approved';
        update acc;
        Test.stopTest();

        Account updatedAcc = [SELECT LMS_Status__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('Approved', updatedAcc.LMS_Status__c, 'Account status should be updated to Approved.');
    }

    @isTest
    static void testAccountUpdateRejected() {
        // Create Account
        Account acc = new Account(
            Name = 'Test Rejection Account',
            LMS_Status__c = 'Pending Review',
            Type = 'End User' // Set type to 'End User' so LMSEndUserRejectedQueueable deletes it
        );
        insert acc;

        Test.startTest();
        // Update to Rejected
        acc.LMS_Status__c = 'Rejected';
        acc.Rejection_Comments__c = 'Invalid details';
        update acc;
        Test.stopTest();

        // Account should be deleted by the LMSEndUserRejectedQueueable
        List<Account> remainingAccs = [SELECT Id FROM Account WHERE Id = :acc.Id];
        System.assertEquals(0, remainingAccs.size(), 'Account should be deleted after rejection.');
    }
}