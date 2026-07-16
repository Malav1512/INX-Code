@isTest
public class LMSTestHelper {
    public static Id getPartnerCommunityProfileId() {
        List<Profile> profiles = [SELECT Id FROM Profile WHERE UserLicense.Name = 'Partner Community' AND Name != 'Partner Community User' AND Name != 'Partner Community Login User' LIMIT 1];
        if (!profiles.isEmpty()) {
            return profiles[0].Id;
        }
        profiles = [SELECT Id FROM Profile WHERE Name = 'Partner Community User' LIMIT 1];
        if (!profiles.isEmpty()) {
            return profiles[0].Id;
        }
        profiles = [SELECT Id FROM Profile WHERE Name LIKE '%Community%' LIMIT 1];
        if (!profiles.isEmpty()) {
            return profiles[0].Id;
        }
        return null;
    }

    public static User getOrCreatePartnerUser() {
        // Try to query an active portal user in the database first
        List<User> users = [SELECT Id, AccountId, ContactId, Email, FirstName, LastName, ProfileId FROM User WHERE AccountId != null AND ContactId != null AND IsActive = true LIMIT 1];
        if (!users.isEmpty()) {
            return users[0];
        }

        // None exists, let's create a UserRole and System Administrator user
        UserRole portalRole = [SELECT Id FROM UserRole LIMIT 1];
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        
        User adminUser = new User(
            Alias = 'admTst',
            Email = 'adminpartnercreator@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'AdminTester',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            UserRoleId = portalRole.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'adminpartnercreator' + DateTime.now().getTime() + '@example.com'
        );
        insert adminUser;

        User portalUser;
        System.runAs(adminUser) {
            Account partnerAcc = new Account(Name = 'Test Partner Account Helper');
            insert partnerAcc;
            partnerAcc.IsPartner = true;
            update partnerAcc;

            Contact con = new Contact(LastName = 'PartnerContactHelper', AccountId = partnerAcc.Id, Email = 'partnerconhelper@example.com');
            insert con;

            Id communityProfileId = getPartnerCommunityProfileId();
            if (communityProfileId != null) {
                try {
                    portalUser = new User(
                        Alias = 'parhlp',
                        Email = 'partnerconhelper@example.com',
                        EmailEncodingKey = 'UTF-8',
                        LastName = 'PartnerHelper',
                        LanguageLocaleKey = 'en_US',
                        LocaleSidKey = 'en_US',
                        ProfileId = communityProfileId,
                        TimeZoneSidKey = 'America/Los_Angeles',
                        UserName = 'partnerhelper' + DateTime.now().getTime() + '@example.com',
                        ContactId = con.Id
                    );
                    insert portalUser;
                } catch (Exception e) {
                    System.debug('Could not create partner community user (external profiles likely disabled): ' + e.getMessage());
                }
            }
        }
        
        if (portalUser != null) {
            return [SELECT Id, AccountId, ContactId, Email, FirstName, LastName, ProfileId FROM User WHERE Id = :portalUser.Id];
        }
        
        // Fallback: return the system admin
        return [SELECT Id, AccountId, ContactId, Email, FirstName, LastName, ProfileId FROM User WHERE Id = :adminUser.Id];
    }
}