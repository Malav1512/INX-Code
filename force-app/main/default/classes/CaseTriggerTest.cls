@isTest
public class CaseTriggerTest {

    @isTest
    static void testCaseInsertAndNotifications() {
        // Setup Partner Account and Contact
        Account partnerAcc = new Account(Name = 'Partner Account CaseTest');
        insert partnerAcc;
        partnerAcc.IsPartner = true;
        update partnerAcc;

        Contact con = new Contact(
            LastName = 'PartnerContactCase', 
            AccountId = partnerAcc.Id, 
            Email = 'partnerconcase@example.com',
            Contact_Status__c = 'In Active'
        );
        insert con;

        // Query profile for partner community
        Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];
        
        User portalUser = new User(
            Alias = 'partcst',
            Email = 'partnerconcase@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PartnerLastName',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = communityProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'partnerusercase' + DateTime.now().getTime() + '@example.com',
            ContactId = con.Id
        );
        insert portalUser;

        System.runAs(portalUser) {
            Test.startTest();

            // Insert Case referencing the inactive contact
            Case c = new Case(
                Subject = 'Test Case Insert',
                Description = 'This is a test case description',
                ContactId = con.Id,
                AccountId = partnerAcc.Id,
                Priority = 'High',
                Status = 'New'
            );
            insert c;

            Test.stopTest();

            // Verify Contact status was updated to Active
            Contact updatedCon = [SELECT Contact_Status__c FROM Contact WHERE Id = :con.Id];
            System.assertEquals('Active', updatedCon.Contact_Status__c, 'Contact status should be updated to Active.');

            // Verify Portal Notifications were created
            List<Portal_Notification__c> notifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE Target_Record_Id__c = :c.Id AND Title__c = 'Support ticket submitted — confirmation'
            ];
            System.assert(!notifs.isEmpty(), 'Portal notifications should be created on Case insert.');
        }
    }

    @isTest
    static void testCaseUpdateStatus() {
        // Setup Account and Case
        Account acc = new Account(Name = 'Test Case Account');
        insert acc;

        Case c = new Case(
            Subject = 'Test Case Update',
            AccountId = acc.Id,
            Status = 'New',
            Priority = 'Medium'
        );
        insert c;

        Test.startTest();
        // Update Case status to trigger update notification logic
        c.Status = 'In Progress';
        update c;
        Test.stopTest();

        // Verify Portal Notifications for update
        List<Portal_Notification__c> notifs = [
            SELECT Id, Title__c, Body__c, User__c 
            FROM Portal_Notification__c 
            WHERE Target_Record_Id__c = :c.Id AND Title__c = 'Ticket status update'
        ];
        System.assert(!notifs.isEmpty(), 'Portal notifications should be created on Case status update.');
    }
}