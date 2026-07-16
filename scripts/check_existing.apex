// Check if the End User account and contact were already created
List<Account> existingAccts = [SELECT Id, Name, ParentId, IsPartner FROM Account WHERE Name = 'End User - AMC'];
System.debug('Existing End User accounts: ' + existingAccts.size());
for (Account a : existingAccts) {
    System.debug('Account: ' + a.Id + ' | Name: ' + a.Name + ' | ParentId: ' + a.ParentId + ' | IsPartner: ' + a.IsPartner);
}

List<Contact> existingContacts = [SELECT Id, FirstName, LastName, AccountId, Account.Name FROM Contact WHERE LastName = 'User' AND FirstName = 'End'];
System.debug('Existing End User contacts: ' + existingContacts.size());
for (Contact c : existingContacts) {
    System.debug('Contact: ' + c.Id + ' | Name: ' + c.FirstName + ' ' + c.LastName + ' | AccountId: ' + c.AccountId + ' | Account: ' + c.Account.Name);
}
