// Step 1: Create End User Account with AMC as Parent
Account endUserAcct = new Account();
endUserAcct.Name = 'End User - AMC';
endUserAcct.ParentId = '001Aq000013xxX2IAI'; // AMC Partner Account
endUserAcct.RecordTypeId = '012Aq000004DEZ7IAO'; // RLM Record Type
endUserAcct.OwnerId = '00515000007FjPKAA0'; // Same owner as AMC
insert endUserAcct;
System.debug('End User Account created: ' + endUserAcct.Id);

// Step 2: Enable as Partner Account
endUserAcct.IsPartner = true;
update endUserAcct;
System.debug('Account enabled as Partner');

// Step 3: Create Contact under End User Account
Contact endUserContact = new Contact();
endUserContact.FirstName = 'End';
endUserContact.LastName = 'User';
endUserContact.Email = 'enduser@invixium.test.com';
endUserContact.AccountId = endUserAcct.Id;
insert endUserContact;
System.debug('Contact created: ' + endUserContact.Id);

// Step 4: Create Partner Community User
Profile partnerProfile = [SELECT Id, Name FROM Profile WHERE Name = 'Partner Community User' LIMIT 1];
Long ts = System.currentTimeMillis();
User endUser = new User();
endUser.FirstName = 'End';
endUser.LastName = 'User';
endUser.Email = 'enduser@invixium.test.com';
endUser.Username = 'enduser@invixium.' + ts + '.com';
endUser.Alias = 'endusr';
endUser.ContactId = endUserContact.Id;
endUser.ProfileId = partnerProfile.Id;
endUser.EmailEncodingKey = 'UTF-8';
endUser.LanguageLocaleKey = 'en_US';
endUser.LocaleSidKey = 'en_US';
endUser.TimeZoneSidKey = 'America/New_York';
endUser.IsActive = true;
insert endUser;
System.debug('User created: ' + endUser.Id + ' | Username: ' + endUser.Username);

// Step 5: Set password (in try-catch so creation is not rolled back)
try {
    System.setPassword(endUser.Id, 'Invixium@Portal2026');
    System.debug('Password set to: Invixium@Portal2026');
} catch (Exception e) {
    System.debug('Password set failed: ' + e.getMessage());
    System.debug('You will need to set the password manually');
}

System.debug('=== SUMMARY ===');
System.debug('Account ID: ' + endUserAcct.Id);
System.debug('Account Name: End User - AMC');
System.debug('Parent Account: AMC (001Aq000013xxX2IAI)');
System.debug('Contact ID: ' + endUserContact.Id);
System.debug('User ID: ' + endUser.Id);
System.debug('Username: ' + endUser.Username);
