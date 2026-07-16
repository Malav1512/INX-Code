User u = [SELECT Id, Name FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
System.runAs(u) {
    try {
        User me = [SELECT ContactId, Contact.AccountId, Contact.Account.ParentId, Contact.Account.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        System.debug('User ContactId: ' + me.ContactId);
        System.debug('User Contact AccountId: ' + me.Contact.AccountId);
        System.debug('User Contact Account Name: ' + me.Contact.Account.Name);
        System.debug('User Contact Account ParentId: ' + me.Contact.Account.ParentId);
        
        // Let's run getEndUserDashboardData
        PartnerPortalDashboardController.EndUserDashboardData data = PartnerPortalDashboardController.getEndUserDashboardData();
        System.debug('Dashboard isEndUser: ' + data.isEndUser);
    } catch (Exception e) {
        System.debug('Error in System.runAs: ' + e.getMessage() + '\n' + e.getStackTraceString());
    }
}
