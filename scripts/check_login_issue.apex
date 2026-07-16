// Check if user account is locked and network membership
User u = [SELECT Id, Username, IsActive, Name, ProfileId, Profile.Name, 
           UserType, ContactId
    FROM User WHERE Username = 'amc.partner@invixium.1781271673034.com' LIMIT 1];
System.debug('User: ' + u.Name);
System.debug('Username: ' + u.Username);
System.debug('IsActive: ' + u.IsActive);
System.debug('Profile: ' + u.Profile.Name);
System.debug('UserType: ' + u.UserType);
System.debug('ContactId: ' + u.ContactId);

// Check login history for lock
List<LoginHistory> loginAttempts = [SELECT LoginTime, Status, LoginType, SourceIp 
    FROM LoginHistory WHERE UserId = :u.Id ORDER BY LoginTime DESC LIMIT 10];
for (LoginHistory lh : loginAttempts) {
    System.debug('LoginHistory: ' + lh.LoginTime + ' | Status: ' + lh.Status + ' | Type: ' + lh.LoginType);
}

// Check if user is in the network
List<NetworkMember> members = [SELECT Id, NetworkId, MemberId, DefaultGroupNotificationFrequency 
    FROM NetworkMember WHERE MemberId = :u.Id];
System.debug('Network memberships: ' + members.size());
for (NetworkMember nm : members) {
    System.debug('NetworkMember: NetworkId=' + nm.NetworkId + ' MemberId=' + nm.MemberId);
}

// Get the network info
List<Network> networks = [SELECT Id, Name, Status FROM Network WHERE Name LIKE '%Partner%'];
for (Network n : networks) {
    System.debug('Network: ' + n.Name + ' | Id: ' + n.Id + ' | Status: ' + n.Status);
}

// Check UserLogin for frozen status
List<UserLogin> userLogins = [SELECT Id, UserId, IsFrozen, IsPasswordLocked 
    FROM UserLogin WHERE UserId = :u.Id];
for (UserLogin ul : userLogins) {
    System.debug('UserLogin: IsFrozen=' + ul.IsFrozen + ' | IsPasswordLocked=' + ul.IsPasswordLocked);
}
