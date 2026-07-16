User u = [SELECT Contact.AccountId, Contact.Account.ParentId FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
Id accountId = u.Contact.AccountId;
Boolean isEndUser = (accountId != null && u.Contact.Account.ParentId != null);
System.debug('User: ' + u.Id);
System.debug('AccountId: ' + accountId);
System.debug('ParentId: ' + u.Contact.Account.ParentId);
System.debug('isEndUser evaluates to: ' + isEndUser);

// Let's check what counts would be returned
Integer serverCount = [SELECT Count() FROM Server__c WHERE Account__c = :accountId];
Integer activeLicenseCount = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND Server__r.Account__c = :accountId];
System.debug('serverCount: ' + serverCount);
System.debug('activeLicenseCount: ' + activeLicenseCount);
