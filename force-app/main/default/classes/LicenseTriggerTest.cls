@isTest
public class LicenseTriggerTest {

    @isTest
    static void testLicenseInsertAndNotifications() {
        // Setup Partner Account
        Account partnerAcc = new Account(Name = 'Partner Account LicenseTest');
        insert partnerAcc;
        partnerAcc.IsPartner = true;
        update partnerAcc;

        Contact con = new Contact(LastName = 'PartnerContactLicense', AccountId = partnerAcc.Id, Email = 'partnerconlicense@example.com');
        insert con;

        // Query profile for partner community
        Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];
        
        User portalUser = new User(
            Alias = 'partlic',
            Email = 'partnerconlicense@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PartnerLastName',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = communityProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'partneruserlicense' + DateTime.now().getTime() + '@example.com',
            ContactId = con.Id
        );
        insert portalUser;

        System.runAs(portalUser) {
            // Create Customer Account (ParentId = partnerAcc.Id)
            Account customerAcc = new Account(
                Name = 'Customer Account LicenseTest',
                ParentId = partnerAcc.Id
            );
            insert customerAcc;

            // Create Server
            Server__c srv = new Server__c(
                Name = 'Test License Server',
                Account__c = customerAcc.Id,
                ServerId__c = 1234,
                IsActive__c = true
            );
            insert srv;

            Test.startTest();

            // Insert License
            License__c lic = new License__c(
                Name = 'LIC-1111',
                Server__c = srv.Id,
                DateExpires__c = DateTime.now().addMonths(1),
                Renewal_Opportunity_Window__c = 3
            );
            insert lic;

            // Update License (to trigger after update logic)
            lic.Renewal_Opportunity_Window__c = 4;
            update lic;

            Test.stopTest();

            // Verify Portal Notifications were created for insert
            List<Portal_Notification__c> insertNotifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE Target_Record_Id__c = :lic.Id AND Title__c = 'New License Generated'
            ];
            System.assert(!insertNotifs.isEmpty(), 'New License Generated portal notifications should be created.');

            // Verify Portal Notifications were created for expiry
            List<Portal_Notification__c> expiryNotifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE Target_Record_Id__c = :lic.Id AND Title__c = 'ASC Expiring Soon'
            ];
            System.assert(!expiryNotifs.isEmpty(), 'ASC Expiring Soon portal notifications should be created.');
        }
    }
}