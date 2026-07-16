@isTest
public class PartnerEnduserRelationshipTriggerTest {
    
    @isTest
    static void testPartnerTransferNotification() {
        // Find a standard (non-portal) UserRole
        UserRole r;
        List<UserRole> roles = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        if (!roles.isEmpty()) {
            r = roles[0];
        } else {
            r = new UserRole(Name = 'AdminRoleTransferTest');
            insert r;
        }

        // Find standard admin profile
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        
        // Create an Admin user with role
        User adminUser = new User(
            Alias = 'admt',
            Email = 'admin_transfer@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'AdminTestingTransfer',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            UserRoleId = r.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'admintransfer' + DateTime.now().getTime() + '@example.com'
        );
        insert adminUser;

        System.runAs(adminUser) {
            // Create Partner Accounts
            Account partnerAcc1 = new Account(Name = 'Partner Expiry Account 1');
            Account partnerAcc2 = new Account(Name = 'Partner Expiry Account 2');
            insert new List<Account>{ partnerAcc1, partnerAcc2 };
            
            partnerAcc1.IsPartner = true;
            partnerAcc2.IsPartner = true;
            update new List<Account>{ partnerAcc1, partnerAcc2 };
            
            // Create Contacts under Partner Accounts
            Contact con1 = new Contact(LastName = 'PartnerCon1', AccountId = partnerAcc1.Id, Email = 'partner1@example.com');
            Contact con2 = new Contact(LastName = 'PartnerCon2', AccountId = partnerAcc2.Id, Email = 'partner2@example.com');
            insert new List<Contact>{ con1, con2 };

            // Query community profile
            Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];

            // Create Community Users
            User portalUser1 = new User(
                Alias = 'portxp1',
                Email = 'portal1@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PortalUser1',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'portaluser1' + DateTime.now().getTime() + '@example.com',
                ContactId = con1.Id
            );
            
            User portalUser2 = new User(
                Alias = 'portxp2',
                Email = 'portal2@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PortalUser2',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'portaluser2' + DateTime.now().getTime() + '@example.com',
                ContactId = con2.Id
            );
            insert new List<User>{ portalUser1, portalUser2 };

            // Insert Customer Account
            Account customerAcc = new Account(
                Name = 'Customer Account',
                ParentId = partnerAcc1.Id
            );
            insert customerAcc;

            Test.startTest();
            
            // Create Relationship under Partner 1
            Partner_Enduser_Relationship__c rel = new Partner_Enduser_Relationship__c(
                Partner_Account__c = partnerAcc1.Id,
                End_User_Account__c = customerAcc.Id
            );
            insert rel;
            
            // Now transfer to Partner 2
            rel.Partner_Account__c = partnerAcc2.Id;
            update rel;

            Test.stopTest();
            
            // Verify that ParentId has updated to partnerAcc2.Id
            Account updatedCustomer = [SELECT ParentId FROM Account WHERE Id = :customerAcc.Id];
            System.assertEquals(partnerAcc2.Id, updatedCustomer.ParentId, 'Customer Account ParentId should be updated to Partner 2.');
            
            // Verify that a Portal Notification was created for portalUser2
            List<Portal_Notification__c> notifs = [
                SELECT Id, Title__c, Body__c, User__c 
                FROM Portal_Notification__c 
                WHERE User__c = :portalUser2.Id AND Title__c = 'Customer Transferred'
            ];
            System.assertEquals(1, notifs.size(), 'A transfer notification should be created for Partner 2.');
        }
    }
}