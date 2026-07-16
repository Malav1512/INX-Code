User u = [SELECT Id, Username, IsActive FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
List<LoginHistory> lhList = [SELECT LoginTime, Status, LoginType, SourceIp 
                             FROM LoginHistory 
                             WHERE UserId = :u.Id 
                             ORDER BY LoginTime DESC LIMIT 10];
for (LoginHistory lh : lhList) {
    System.debug('EndUser LoginHistory:Time=' + lh.LoginTime + ' | Status=' + lh.Status + ' | Type=' + lh.LoginType);
}

List<UserLogin> ulList = [SELECT Id, IsFrozen, IsPasswordLocked FROM UserLogin WHERE UserId = :u.Id];
for (UserLogin ul : ulList) {
    System.debug('EndUser UserLogin: IsFrozen=' + ul.IsFrozen + ' | IsPasswordLocked=' + ul.IsPasswordLocked);
}
