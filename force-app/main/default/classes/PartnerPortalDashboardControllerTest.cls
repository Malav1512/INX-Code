@isTest
public class PartnerPortalDashboardControllerTest {

    @testSetup
    static void setupData() {
        // Assign a UserRole to current user if they don't have one to prevent portal user creation error
        User thisUser = [SELECT Id, UserRoleId FROM User WHERE Id = :UserInfo.getUserId()];
        if (thisUser.UserRoleId == null) {
            UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
            thisUser.UserRoleId = ur.Id;
            update thisUser;
        }
        
        System.runAs(thisUser) {
            // Create a test account
            Account testAcc = new Account(Name = 'Test Partner Account');
            insert testAcc;
            
            // Create an end user account (child account to test isEndUser = true)
            Account childAcc = new Account(Name = 'Test End User Account', ParentId = testAcc.Id);
            insert childAcc;
            
            // Create contact associated with child account to test end user path
            Contact testCon = new Contact(
                FirstName = 'Test',
                LastName = 'User',
                AccountId = childAcc.Id,
                Email = 'testuser@invixium.com'
            );
            insert testCon;
            
            // Query portal profile
            Profile p;
            try {
                p = [SELECT Id FROM Profile WHERE Name = 'Partner Community User' LIMIT 1];
            } catch (Exception e) {
                p = [SELECT Id FROM Profile WHERE Name LIKE '%Community%' LIMIT 1];
            }
            
            User u = new User(
                Alias = 'testu',
                Email = 'testuser@invixium.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'User',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = p.Id,
                ContactId = testCon.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'testuser' + DateTime.now().getTime() + '@invixium.com'
            );
            insert u;
            
            // Create servers for child account
            Server__c testSrv = new Server__c(
                Name = 'Test Server',
                Account__c = childAcc.Id,
                IsActive__c = false, // test pending activation alert
                ServerEnvironment__c = '1'
            );
            insert testSrv;
            
            // Create active/inactive licenses
            License__c testLic = new License__c(
                Name = 'Test Lic',
                Server__c = testSrv.Id,
                DateExpires__c = DateTime.now().addDays(15) // expires soon alert
            );
            insert testLic;
            
            // Create cases
            Case c1 = new Case(
                Subject = 'Test Case 1',
                Status = 'New',
                Priority = 'High',
                AccountId = childAcc.Id,
                CreatedById = u.Id
            );
            insert c1;
        }
    }
    
    @isTest
    static void testAllDashboardMethods() {
        User u = [SELECT Id FROM User WHERE Alias = 'testu' LIMIT 1];
        System.runAs(u) {
            Test.startTest();
            
            // 1. getPortalDashboardStats
            List<PartnerPortalDashboardController.StatWrapper> stats = PartnerPortalDashboardController.getPortalDashboardStats();
            System.assertNotEquals(null, stats);
            
            // 2. getDashboardChartData
            PartnerPortalDashboardController.ChartDataWrapper data = PartnerPortalDashboardController.getDashboardChartData(Date.today().year());
            System.assertNotEquals(null, data);
            System.assertNotEquals(null, data.caseStatusLabels);
            System.assertNotEquals(null, data.caseStatusCounts);
            
            // 3. getPortalDashboardAlerts
            List<PartnerPortalDashboardController.AlertWrapper> alerts = PartnerPortalDashboardController.getPortalDashboardAlerts();
            System.assertNotEquals(null, alerts);
            
            // 4. getEndUserDashboardData
            PartnerPortalDashboardController.EndUserDashboardData endUserData = PartnerPortalDashboardController.getEndUserDashboardData();
            System.assertNotEquals(null, endUserData);
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testDashboardGuestAndNulls() {
        // Run as standard admin user (not portal user)
        Test.startTest();
        
        PartnerPortalDashboardController.ChartDataWrapper data = PartnerPortalDashboardController.getDashboardChartData(null);
        System.assertNotEquals(null, data);
        
        List<PartnerPortalDashboardController.StatWrapper> stats = PartnerPortalDashboardController.getPortalDashboardStats();
        System.assertNotEquals(null, stats);
        
        List<PartnerPortalDashboardController.AlertWrapper> alerts = PartnerPortalDashboardController.getPortalDashboardAlerts();
        System.assertNotEquals(null, alerts);
        
        PartnerPortalDashboardController.EndUserDashboardData endUserData = PartnerPortalDashboardController.getEndUserDashboardData();
        System.assertNotEquals(null, endUserData);
        
        Test.stopTest();
    }
}
