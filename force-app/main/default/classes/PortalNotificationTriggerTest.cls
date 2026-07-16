@isTest
public class PortalNotificationTriggerTest {
    
    @isTest
    static void testPortalNotificationTrigger() {
        // Find a standard (non-portal) UserRole
        UserRole r;
        List<UserRole> roles = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        if (!roles.isEmpty()) {
            r = roles[0];
        } else {
            r = new UserRole(Name = 'AdminRoleExpiryTest');
            insert r;
        }

        // Find standard admin profile
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        
        // Create an Admin user with role
        User adminUser = new User(
            Alias = 'adme',
            Email = 'admin_expiry@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'AdminTestingExpiry',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            UserRoleId = r.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'adminexpiry' + DateTime.now().getTime() + '@example.com'
        );
        insert adminUser;

        System.runAs(adminUser) {
            // Create Partner Account
            Account partnerAcc = new Account(Name = 'Partner Expiry Account');
            insert partnerAcc;
            partnerAcc.IsPartner = true;
            update partnerAcc;
            
            // Create Contact under Partner Account
            Contact con = new Contact(LastName = 'PartnerConExpiry', AccountId = partnerAcc.Id, Email = 'expirypartner@example.com');
            insert con;

            // Query community profile
            Profile communityProfile = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Partner Community' LIMIT 1];

            // Create Community User
            User portalUser = new User(
                Alias = 'portexp',
                Email = 'portalexpiry@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PortalTestingExpiry',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'portalexpiry' + DateTime.now().getTime() + '@example.com',
                ContactId = con.Id
            );
            insert portalUser;

            // Insert Customer Account (ParentId = partnerAcc.Id)
            Account customerAcc = new Account(
                Name = 'Customer Expiry Account',
                ParentId = partnerAcc.Id
            );
            insert customerAcc;

            // Insert Server
            Server__c srv = new Server__c(
                Name = 'Test Expiry Server',
                Account__c = customerAcc.Id,
                ServerId__c = 1111,
                IsActive__c = true
            );
            insert srv;

            // Insert License
            License__c lic = new License__c(
                Name = 'LIC-EXP-111',
                Server__c = srv.Id,
                DateExpires__c = DateTime.now().addDays(7)
            );
            insert lic;

            Test.startTest();
            
            // Insert Portal Notification of Type License and Title 'License Expiring Soon'
            // to trigger PortalNotificationTrigger
            Portal_Notification__c notif = new Portal_Notification__c(
                User__c = portalUser.Id,
                Title__c = 'License Expiring Soon',
                Body__c = 'License LIC-EXP-111 expires in 7 days.',
                Priority__c = 'High',
                Type__c = 'License',
                Target_Record_Id__c = lic.Id,
                Is_Read__c = false
            );
            insert notif;

            Portal_Notification__c notifASC = new Portal_Notification__c(
                User__c = portalUser.Id,
                Title__c = 'ASC Expiring Soon',
                Body__c = 'Your ASC (License LIC-EXP-111) is expiring soon.',
                Priority__c = 'High',
                Type__c = 'ASC',
                Target_Record_Id__c = lic.Id,
                Is_Read__c = false
            );
            insert notifASC;

            Portal_Notification__c notifExpired = new Portal_Notification__c(
                User__c = portalUser.Id,
                Title__c = 'License Expired',
                Body__c = 'License LIC-EXP-111 has expired today.',
                Priority__c = 'High',
                Type__c = 'License',
                Target_Record_Id__c = lic.Id,
                Is_Read__c = false
            );
            insert notifExpired;

            Test.stopTest();
            
            // Verify that the trigger ran without issues
            System.assertNotEquals(null, notif.Id, 'Notification should be created successfully.');
            System.assertNotEquals(null, notifASC.Id, 'ASC Notification should be created successfully.');
            System.assertNotEquals(null, notifExpired.Id, 'Expired Notification should be created successfully.');
        }
    }

    @isTest
    static void testCustomerTransferredNotification() {
        // Setup Partner Account and Contact
        Account partnerAcc = new Account(Name = 'Partner Transfer Account');
        insert partnerAcc;
        partnerAcc.IsPartner = true;
        update partnerAcc;
        
        Contact con = new Contact(LastName = 'PartnerConTransfer', AccountId = partnerAcc.Id, Email = 'transfercon@example.com');
        insert con;

        // Query community profile
        Profile communityProfile = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Partner Community' LIMIT 1];

        // Create Community User
        User portalUser = new User(
            Alias = 'porttrn',
            Email = 'portaltransfer@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PortalTestingTransfer',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = communityProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'portaltransfer' + DateTime.now().getTime() + '@example.com',
            ContactId = con.Id
        );
        insert portalUser;

        Test.startTest();
        // Insert Customer Transferred Portal Notification
        Portal_Notification__c notif = new Portal_Notification__c(
            User__c = portalUser.Id,
            Title__c = 'Customer Transferred',
            Body__c = 'Customer has been transferred.',
            Priority__c = 'Medium',
            Type__c = 'Customer',
            Is_Read__c = false
        );
        insert notif;
        Test.stopTest();

        System.assertNotEquals(null, notif.Id, 'Customer Transferred Notification should be created successfully.');
    }
}