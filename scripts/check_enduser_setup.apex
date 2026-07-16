// Check Account Record Types
List<RecordType> rts = [SELECT Id, Name, DeveloperName, SObjectType FROM RecordType WHERE SObjectType = 'Account' AND IsActive = true];
for (RecordType rt : rts) {
    System.debug('AccountRT: ' + rt.Name + ' | DevName: ' + rt.DeveloperName + ' | Id: ' + rt.Id);
}

// Check community profiles
List<Profile> profiles = [SELECT Id, Name FROM Profile WHERE Name LIKE '%Community%' OR Name LIKE '%Partner%' OR Name LIKE '%Portal%' OR Name LIKE '%Customer%'];
for (Profile p : profiles) {
    System.debug('Profile: ' + p.Name + ' | Id: ' + p.Id);
}

// Check the AMC account details
Account amc = [SELECT Id, Name, RecordType.Name, OwnerId FROM Account WHERE Id = '001Aq000013xxX2IAI'];
System.debug('AMC Account: ' + amc.Name + ' | RT: ' + amc.RecordType.Name + ' | Owner: ' + amc.OwnerId);
