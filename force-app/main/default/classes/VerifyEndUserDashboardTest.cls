@isTest
private class VerifyEndUserDashboardTest {
    @isTest
    static void testDashboardAsEndUser() {
        User u = [SELECT Id, Name FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
        System.runAs(u) {
            User me = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            List<Contact> contacts = (me.ContactId != null) ? [SELECT AccountId, Account.ParentId, Account.Name FROM Contact WHERE Id = :me.ContactId LIMIT 1] : new List<Contact>();
            Contact con = !contacts.isEmpty() ? contacts[0] : null;
            System.debug('TEST_DEBUG_START');
            System.debug('User ContactId: ' + (me != null ? me.ContactId : null));
            System.debug('User Contact AccountId: ' + (con != null ? con.AccountId : null));
            System.debug('User Contact Account Name: ' + (con != null ? con.Account.Name : null));
            System.debug('User Contact Account ParentId: ' + (con != null ? con.Account.ParentId : null));
            
            // Let's run getEndUserDashboardData
            PartnerPortalDashboardController.EndUserDashboardData data = PartnerPortalDashboardController.getEndUserDashboardData();
            System.debug('Dashboard isEndUser: ' + data.isEndUser);
            System.debug('TEST_DEBUG_END');
        }
    }
}