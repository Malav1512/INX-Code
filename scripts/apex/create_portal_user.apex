// 1. Setup Data: Account and Contact
// Community users must be associated with a Contact which is associated with an Account
Account portalAccount = new Account(Name = 'ACM Partner');
insert portalAccount;

Contact portalContact = new Contact(
    FirstName = 'ACM',
    LastName = 'Partner',
    AccountId = portalAccount.Id,
    Email = 'acmpartner@invixium.com'
);
insert portalContact;

// 2. Identify the Profile
// 'Partner Community User' is usually used for Partner Portals
Profile portalProfile = [SELECT Id FROM Profile WHERE Name = 'Partner Community User' LIMIT 1];

// 3. Create the Portal User
String uniqueIdentifier = String.valueOf(System.currentTimeMillis()).substring(5);
User portalUser = new User(
    FirstName = 'ACM',
    LastName = 'Partner',
    Email = 'acmpartner@invixium.com',
    Username = 'acmpartner@invixium.' + uniqueIdentifier + '.com',
    Alias = 'acmpt',
    CommunityNickname = 'acmpartner_' + uniqueIdentifier,
    TimeZoneSidKey = 'America/Los_Angeles',
    LocaleSidKey = 'en_US',
    EmailEncodingKey = 'UTF-8',
    ProfileId = portalProfile.Id,
    LanguageLocaleKey = 'en_US',
    ContactId = portalContact.Id
);

insert portalUser;

System.debug('✅ SUCCESS: Portal User Created!');
System.debug('Username: ' + portalUser.Username);
System.debug('Contact ID: ' + portalContact.Id);
System.debug('Account ID: ' + portalAccount.Id);
System.debug('👉 NEXT STEP: Go to Experience Builder > Settings > Members and add "Partner Community User" profile to the site.');
