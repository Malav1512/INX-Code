@isTest
public class ServerTriggerTest {

    public class LMSMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"success": true, "data": {"LMS_ServerId": "7777"}}');
            return res;
        }
    }

    @isTest
    static void testServerInsertAndNotifications() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        // Setup Partner Account and Contact
        Account partnerAcc = new Account(Name = 'Partner Account ServerTest');
        insert partnerAcc;
        partnerAcc.IsPartner = true;
        update partnerAcc;

        Contact con = new Contact(LastName = 'PartnerContactServer', AccountId = partnerAcc.Id, Email = 'partnerconserver@example.com');
        insert con;

        // Query profile for partner community
        Profile communityProfile = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Partner Community' LIMIT 1];
        
        User portalUser = new User(
            Alias = 'partsrv',
            Email = 'partnerconserver@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PartnerLastName',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = communityProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'partneruserserver' + DateTime.now().getTime() + '@example.com',
            ContactId = con.Id
        );
        insert portalUser;

        System.runAs(portalUser) {
            // Create Customer Account (ParentId = partnerAcc.Id)
            Account customerAcc = new Account(
                Name = 'Customer Account ServerTest',
                ParentId = partnerAcc.Id
            );
            insert customerAcc;

            Test.startTest();

            // Insert Server in Pending Review status
            Server__c srv = new Server__c(
                Name = 'Test Pending Server',
                Account__c = customerAcc.Id,
                LMS_Status__c = 'Pending Review',
                IsActive__c = true
            );
            insert srv;

            Test.stopTest();

            // Verify Portal Notifications were created for insert
            List<Portal_Notification__c> insertNotifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE Target_Record_Id__c = :srv.Id AND Title__c = 'New Server Registered'
            ];
            System.assert(!insertNotifs.isEmpty(), 'New Server Registered portal notifications should be created.');
        }
    }

    @isTest
    static void testServerInsertApproved() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        Account acc = new Account(Name = 'Test Approved Server Acc');
        insert acc;

        Test.startTest();
        Server__c srv = new Server__c(
            Name = 'Test Approved Server',
            Account__c = acc.Id,
            LMS_Status__c = 'Approved',
            IsActive__c = true
        );
        insert srv;
        Test.stopTest();

        System.assertNotEquals(null, srv.Id, 'Server should be inserted successfully.');
    }

    @isTest
    static void testServerUpdateApprovedAndRejected() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        // Setup Accounts and Relationship
        Account partnerAcc = new Account(Name = 'Partner Server Update Acc');
        insert partnerAcc;
        partnerAcc.IsPartner = true;
        update partnerAcc;

        Account customerAcc = new Account(
            Name = 'Customer Server Update Acc',
            ParentId = partnerAcc.Id
        );
        insert customerAcc;

        Partner_Enduser_Relationship__c rel = new Partner_Enduser_Relationship__c(
            Partner_Account__c = partnerAcc.Id,
            End_User_Account__c = customerAcc.Id,
            LMS_End_User_Id__c = 9999
        );
        insert rel;

        // Create Server
        Server__c srv = new Server__c(
            Name = 'Test Update Server',
            Account__c = customerAcc.Id,
            LMS_Status__c = 'Pending Review',
            IsActive__c = true
        );
        insert srv;

        Test.startTest();
        
        // Update status to Approved
        srv.LMS_Status__c = 'Approved';
        update srv;

        // Reset to pending and update to Rejected
        srv.LMS_Status__c = 'Pending Review';
        update srv;
        
        srv.LMS_Status__c = 'Rejected';
        srv.Rejection_Comments__c = 'Rejected for testing';
        update srv;

        Test.stopTest();

        // Verify Server status is updated to Rejected
        Server__c updatedSrv = [SELECT LMS_Status__c FROM Server__c WHERE Id = :srv.Id];
        System.assertEquals('Rejected', updatedSrv.LMS_Status__c, 'Server status should be Rejected.');
    }
}