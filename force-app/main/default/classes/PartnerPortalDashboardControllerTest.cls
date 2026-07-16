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
            
            // Create contact associated with partner account
            Contact testCon = new Contact(
                FirstName = 'Test',
                LastName = 'User',
                AccountId = testAcc.Id,
                Email = 'testuser@invixium.com'
            );
            insert testCon;
            
            // Create contact associated with child account to test end user path
            Contact testConChild = new Contact(
                FirstName = 'TestChild',
                LastName = 'UserChild',
                AccountId = childAcc.Id,
                Email = 'testchild@invixium.com'
            );
            insert testConChild;
            
            // Query portal profile
            Profile p = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];
            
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

            User uChild = new User(
                Alias = 'tstchld',
                Email = 'testchild@invixium.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'UserChild',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = p.Id,
                ContactId = testConChild.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'testchild' + DateTime.now().getTime() + '@invixium.com'
            );
            insert uChild;
            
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

            Case rmaCase = new Case(
                Subject = 'Test RMA Case',
                Status = 'New',
                Priority = 'High',
                AccountId = childAcc.Id,
                CreatedById = u.Id,
                RMA_Number__c = 'RMA-001',
                RMA_Status__c = 'Initiated'
            );
            insert rmaCase;

            RMA_Device_Detail__c rmaDetail = new RMA_Device_Detail__c(
                Case__c = rmaCase.Id,
                of_Devices__c = 1
            );
            insert rmaDetail;

            rmaCase.custom_rma_number__c = 'RMA-001';
            rmaCase.custom_rma_status__c = 'Initiated';
            rmaCase.custom_rma_category__c = 'Normal RMA';
            rmaCase.custom_rma_devices_sent_to__c = 'Canada';
            rmaCase.RMA_by_Business_Category__c = 'Enterprise Access';
            rmaCase.custom_rma_initiate_date__c = Date.today();
            update rmaCase;

            Partner_Enduser_Relationship__c rel = new Partner_Enduser_Relationship__c(
                Partner_Account__c = testAcc.Id,
                End_User_Account__c = childAcc.Id,
                LMS_Status__c = 'Approved'
            );
            insert rel;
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
            PartnerPortalDashboardController.StatWrapper openRmaStat;
            for (PartnerPortalDashboardController.StatWrapper stat : stats) {
                if (stat.label == 'Open RMA') {
                    openRmaStat = stat;
                    break;
                }
            }
            System.assertNotEquals(null, openRmaStat);
            System.assertEquals('1', openRmaStat.value);
            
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

        User uChild = [SELECT Id FROM User WHERE Alias = 'tstchld' LIMIT 1];
        System.runAs(uChild) {
            PartnerPortalDashboardController.getPortalDashboardStats();
            PartnerPortalDashboardController.getDashboardChartData(Date.today().year());
            PartnerPortalDashboardController.getPortalDashboardAlerts();
            PartnerPortalDashboardController.getEndUserDashboardData();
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

    @isTest
    static void testAdditionalDashboardScenarios() {
        Test.startTest();
        
        // 1. Test fillMockEndUserData
        PartnerPortalDashboardController.EndUserDashboardData endUserData = new PartnerPortalDashboardController.EndUserDashboardData();
        PartnerPortalDashboardController.fillMockEndUserData(endUserData);
        System.assertEquals(true, endUserData.isEndUser);
        
        // 2. Test high severity alert path by inserting an expiring license with < 10 days left
        Account childAcc = [SELECT Id FROM Account WHERE Name = 'Test End User Account' LIMIT 1];
        Server__c testSrv = [SELECT Id FROM Server__c WHERE Account__c = :childAcc.Id LIMIT 1];
        
        License__c criticalLic = new License__c(
            Name = 'Critical Lic',
            Server__c = testSrv.Id,
            DateExpires__c = DateTime.now().addDays(5) // < 10 days left -> high alert
        );
        insert criticalLic;
        
        // Test high priority alerts retrieve
        List<PartnerPortalDashboardController.AlertWrapper> alerts = PartnerPortalDashboardController.getPortalDashboardAlerts();
        System.assertNotEquals(null, alerts);
        
        Test.stopTest();
    }

    @isTest
    static void testDashboardGuestAndExceptionScenarios() {
        List<User> guestUsers = [SELECT Id FROM User WHERE UserType = 'Guest' AND IsActive = true LIMIT 1];
        if (!guestUsers.isEmpty()) {
            System.runAs(guestUsers[0]) {
                PartnerPortalDashboardController.getPortalDashboardStats();
            }
        }
        
        // Instantiate ChartDataWrapper fields for coverage
        PartnerPortalDashboardController.ChartDataWrapper cd = new PartnerPortalDashboardController.ChartDataWrapper();
        cd.caseStatusCounts = new List<Integer>{1};
        cd.caseStatusLabels = new List<String>{'New'};
        cd.barLabels = new List<String>{'Jan'};
        cd.totalServers = new List<Integer>{1};
        cd.activeServers = new List<Integer>{1};
        cd.licenseExpiryCounts = new List<Integer>{1};
    }

    @isTest
    static void testExceptionsAsRestrictedUser() {
        Profile minAccessProfile = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1];
        User restrictedUser = new User(
            Alias = 'restusr',
            Email = 'restricted@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Restricted',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = minAccessProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'restricted' + DateTime.now().getTime() + '@example.com'
        );
        insert restrictedUser;
        
        System.runAs(restrictedUser) {
            PartnerPortalDashboardController.getPortalDashboardStats();
            PartnerPortalDashboardController.getDashboardChartData(Date.today().year());
            PartnerPortalDashboardController.getPortalDashboardAlerts();
            PartnerPortalDashboardController.getEndUserDashboardData();
        }
    }
}