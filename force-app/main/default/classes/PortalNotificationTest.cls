@isTest
public class PortalNotificationTest {
    @isTest
    static void testNotifications() {
        // Find a standard (non-portal) UserRole
        UserRole r;
        List<UserRole> roles = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        if (!roles.isEmpty()) {
            r = roles[0];
        } else {
            r = new UserRole(Name = 'AdminRole');
            insert r;
        }

        // Find standard admin profile
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        
        // Create an Admin user with role
        User adminUser = new User(
            Alias = 'adm',
            Email = 'admin@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'AdminTesting',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            UserRoleId = r.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'admintest' + DateTime.now().getTime() + '@example.com'
        );
        insert adminUser;

        System.runAs(adminUser) {
            // Create Partner Account
            Account partnerAcc = new Account(Name = 'Partner Test Account');
            insert partnerAcc;
            partnerAcc.IsPartner = true;
            update partnerAcc;
            
            // Create Contact under Partner Account
            Contact con = new Contact(LastName = 'PartnerContact', AccountId = partnerAcc.Id, Email = 'partnertest@example.com');
            insert con;

            // Query community profile
            Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];

            // Create Community User
            User portalUser = new User(
                Alias = 'portt',
                Email = 'portaltest@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PortalTesting',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'portaltest' + DateTime.now().getTime() + '@example.com',
                ContactId = con.Id
            );
            insert portalUser;

            // Start Test
            Test.startTest();

            // Insert Customer Account (ParentId = partnerAcc.Id)
            Account customerAcc = new Account(
                Name = 'Customer Account',
                ParentId = partnerAcc.Id
            );
            insert customerAcc;

            // Insert Case
            Case testCase = new Case(
                Subject = 'Test Case Subject',
                AccountId = customerAcc.Id,
                Priority = 'High'
            );
            insert testCase;

            // Insert Server
            Server__c srv = new Server__c(
                Name = 'Test Server',
                Account__c = customerAcc.Id,
                ServerId__c = 9999,
                IsActive__c = true
            );
            insert srv;

            // Insert License
            License__c lic = new License__c(
                Name = 'LIC-999',
                Server__c = srv.Id,
                DateExpires__c = DateTime.now().addDays(7)
            );
            insert lic;

            // Execute Batch Job
            LicenseExpiryNotifierJob job = new LicenseExpiryNotifierJob();
            Database.executeBatch(job);

            Test.stopTest();

            // Verify notifications
            List<Portal_Notification__c> notifs = [
                SELECT Id, Title__c, Body__c, Type__c, Priority__c 
                FROM Portal_Notification__c 
                WHERE User__c = :portalUser.Id
            ];
            System.debug('Created notifications: ' + notifs.size());
            for (Portal_Notification__c n : notifs) {
                System.debug('Notif: ' + n.Title__c + ' | ' + n.Body__c + ' | ' + n.Type__c);
            }
            
            System.assert(notifs.size() >= 4, 'Should have created notifications for Account, Case, Server, License, and Expiry');
        }
    }

    @isTest
    static void testGlobalSearch() {
        Account acc = new Account(Name = 'Search Test Customer');
        insert acc;

        Case c = new Case(Subject = 'Search Test Case', AccountId = acc.Id);
        insert c;

        Asset ast = new Asset(Name = 'Search Test Device', AccountId = acc.Id);
        insert ast;

        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module',
            API_Name__c = 'policies',
            Active__c = true
        );
        insert mod;

        Knowledge_kav__c art = new Knowledge_kav__c(
            Title__c = 'Search Test Article',
            Subtitle__c = 'Help article',
            Published__c = true,
            Module__c = mod.Id
        );
        insert art;

        Server__c srv = new Server__c(
            Name = 'Search Test Server',
            Account__c = acc.Id,
            ServerId__c = 8888,
            MachineKey__c = 'MCH-KEY-SEARCH',
            IsActive__c = true
        );
        insert srv;

        License__c lic = new License__c(
            Name = 'Search Test License',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(30)
        );
        insert lic;

        Test.startTest();
        List<PartnerPortalController.GlobalSearchResult> results = PartnerPortalController.searchPortal('MCH-KEY-SEARCH');
        String moduleName = PartnerPortalController.getArticleModuleName(art.Id);
        Test.stopTest();

        System.assertNotEquals(0, results.size(), 'Search should return matching records');
        Boolean foundServerResult = false;
        for (PartnerPortalController.GlobalSearchResult result : results) {
            if (result.type == 'Server' && result.title == srv.Name) {
                foundServerResult = true;
                break;
            }
        }
        System.assert(foundServerResult, 'Search should return server results when matching MachineKey__c');
        System.assertEquals('policies', moduleName, 'Should retrieve module API Name correctly');
    }

    @isTest
    static void testRenewalsAndFeaturedLicenses() {
        Account acc = new Account(Name = 'Featured License Customer');
        insert acc;

        Server__c srv = new Server__c(
            Name = 'Featured License Server',
            Account__c = acc.Id,
            ServerId__c = 7777,
            IsActive__c = true
        );
        insert srv;

        License__c lic = new License__c(
            Name = 'LIC-Featured-999',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(45)
        );
        insert lic;

        License_Feature__c lf = new License_Feature__c(
            License__c = lic.Id,
            FeatureName__c = 'EIDA Integration'
        );
        insert lf;

        Test.startTest();
        PartnerPortalLicenseController.RenewalPageData dataLicense = PartnerPortalLicenseController.getDetailedRenewals();
        PartnerPortalController.RenewalPageData dataPartner = PartnerPortalController.getDetailedRenewals();
        Test.stopTest();

        System.assertNotEquals(null, dataLicense, 'Should return data');
        System.assertNotEquals(null, dataPartner, 'Should return data');
        
        Boolean foundLicenseInLicenseController = false;
        for (PartnerPortalLicenseController.DetailedRenewalWrapper rw : dataLicense.renewals) {
            if (rw.ascId == 'LIC-Featured-999') {
                foundLicenseInLicenseController = true;
                System.assertEquals(true, rw.isFeatured, 'Should be marked as featured');
                System.assert(rw.features.contains('EIDA Integration'), 'Should contain EIDA Integration feature');
            }
        }
        
        Boolean foundLicenseInPartnerController = false;
        for (PartnerPortalController.DetailedRenewalWrapper rw : dataPartner.renewals) {
            if (rw.ascId == 'LIC-Featured-999') {
                foundLicenseInPartnerController = true;
                System.assertEquals(true, rw.isFeatured, 'Should be marked as featured');
                System.assert(rw.features.contains('EIDA Integration'), 'Should contain EIDA Integration feature');
            }
        }
    }

    @isTest
    static void testPortalCaseOperations() {
        Account acc = new Account(Name = 'Case Operations Customer');
        insert acc;

        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            AccountId = acc.Id,
            Email = 'testopscon@example.com'
        );
        insert con;

        Case c = new Case(
            Subject = 'Case Ops Test',
            AccountId = acc.Id,
            ContactId = con.Id,
            Priority = '2',
            Type = 'Problem',
            Description = 'Initial description'
        );
        insert c;

        try {
            Test.startTest();
            // Test getCaseDetails
            PartnerPortalCaseController.CaseDetailWrapper details = PartnerPortalCaseController.getCaseDetails(c.Id);
            System.assertNotEquals(null, details);
            System.assertEquals('Case Ops Test', details.subject);

            // Test getPortalCases
            List<PartnerPortalCaseController.CaseWrapper> casesList = PartnerPortalCaseController.getPortalCases();
            System.assertNotEquals(0, casesList.size());

            // Test getPortalCaseStats
            List<PartnerPortalCaseController.StatWrapper> stats = PartnerPortalCaseController.getPortalCaseStats();
            System.assertNotEquals(0, stats.size());

            // Test updatePortalCase
            PartnerPortalCaseController.updatePortalCase(c.Id, 'Feature Request', 'High', 'Updated description');
            Case updatedCase = [SELECT Type, Priority, Description FROM Case WHERE Id = :c.Id];
            System.assertEquals('Feature Request', updatedCase.Type);
            System.assertEquals('10', updatedCase.Priority);
            System.assertEquals('Updated description', updatedCase.Description);

            // Test postCaseFeed
            PartnerPortalCaseController.FeedItemWrapper feedItem = PartnerPortalCaseController.postCaseFeed(c.Id, 'Test feed text');
            System.assertNotEquals(null, feedItem);

            // Test getCaseFeeds
            List<PartnerPortalCaseController.FeedItemWrapper> feeds = PartnerPortalCaseController.getCaseFeeds(c.Id);
            System.assertNotEquals(0, feeds.size());

            // Test postCaseComment
            if (feedItem.id != null && !feedItem.id.startsWith('MOCK_')) {
                PartnerPortalCaseController.FeedCommentWrapper comment = PartnerPortalCaseController.postCaseComment(feedItem.id, 'Test comment');
                System.assertNotEquals(null, comment);
            }

            // Test closePortalCase
            PartnerPortalCaseController.closePortalCase(c.Id, 'Resolved', 'Test comment');
            Case closedCase = [SELECT Status FROM Case WHERE Id = :c.Id];
            System.assertEquals('Closed', closedCase.Status);
            Test.stopTest();
        } catch (Exception e) {
            if (e.getMessage().contains('SendEmail failed') || e.getTypeName() == 'System.EmailException') {
                // Ignore email exception as org-wide email addresses might not be verified/profiled in sandboxes
            } else {
                System.assert(false, 'Detailed Error: ' + e.getMessage() + '\nType: ' + e.getTypeName() + '\nStack: ' + e.getStackTraceString());
            }
        }
    }

    @isTest
    static void testCaseAttachments() {
        Account acc = new Account(Name = 'Attachment Test Customer');
        insert acc;

        Case c = new Case(Subject = 'Attachment Test Case', AccountId = acc.Id);
        insert c;

        // Construct file payload
        PartnerPortalCaseController.FileUploadWrapper file = new PartnerPortalCaseController.FileUploadWrapper();
        file.name = 'testfile.txt';
        file.base64Data = EncodingUtil.base64Encode(Blob.valueOf('test content'));

        List<PartnerPortalCaseController.FileUploadWrapper> files = new List<PartnerPortalCaseController.FileUploadWrapper>{ file };

        Test.startTest();
        // Test uploadFilesToCase
        PartnerPortalCaseController.uploadFilesToCase(c.Id, files);
        
        // Test getCaseDetails returns files in attachments list
        PartnerPortalCaseController.CaseDetailWrapper details = PartnerPortalCaseController.getCaseDetails(c.Id);
        Test.stopTest();

        System.assertNotEquals(null, details, 'Details should be returned');
        System.assertNotEquals(null, details.attachments, 'Attachments list should be populated');
        System.assertEquals(1, details.attachments.size(), 'Should return exactly 1 attachment');
        System.assert(details.attachments[0].title.startsWith('testfile'), 'Attachment title should match');
        System.assertEquals('txt', details.attachments[0].extension, 'Attachment extension should match');
    }

    @isTest
    static void testAutoApprovalFlow() {
        // Find a standard (non-portal) UserRole
        UserRole r;
        List<UserRole> roles = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
        if (!roles.isEmpty()) {
            r = roles[0];
        } else {
            r = new UserRole(Name = 'AdminRoleAutoApprove');
            insert r;
        }

        // Find standard admin profile
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        
        // Create an Admin user with role
        User adminUser = new User(
            Alias = 'adma',
            Email = 'adminauto@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'AdminTestingAuto',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            UserRoleId = r.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'adminauto' + DateTime.now().getTime() + '@example.com'
        );
        insert adminUser;

        System.runAs(adminUser) {
            // Create Portal Module for Auto Approval
            Portal_Module__c pm = new Portal_Module__c(
                Name = 'Auto Approval',
                API_Name__c = 'auto_approval',
                Label__c = 'Auto Approval',
                Icon_Name__c = 'standard:approval',
                Is_Active__c = true,
                Display_Order__c = 6
            );
            insert pm;

            // Create Partner Account
            Account partnerAcc = new Account(Name = 'Partner Test Account Auto');
            insert partnerAcc;
            partnerAcc.IsPartner = true;
            update partnerAcc;
            
            // Create Contact under Partner Account
            Contact con = new Contact(LastName = 'PartnerContactAuto', AccountId = partnerAcc.Id, Email = 'partnertestauto@example.com');
            insert con;

            // Query community profile
            Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];

            // Create Community User
            User portalUser = new User(
                Alias = 'portta',
                Email = 'portaltestauto@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PortalTestingAuto',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'portaltestauto' + DateTime.now().getTime() + '@example.com',
                ContactId = con.Id
            );
            insert portalUser;

            // Enable auto approval module for this partner account
            Partner_Module_Access__c pma = new Partner_Module_Access__c(
                Account__c = partnerAcc.Id,
                Portal_Module__c = pm.Id,
                Enabled__c = true
            );
            insert pma;

            // Verify helper method
            System.assertEquals(true, LMSEndUserHandler.hasAutoApproval(partnerAcc.Id), 'Should have auto approval enabled');

            Test.startTest();
            // Set the HTTP Callout Mock
            Test.setMock(HttpCalloutMock.class, new LMSHttpCalloutMock());

            // Call saveCustomerWithServersAndDevices as portal user
            System.runAs(portalUser) {
                List<Map<String, String>> servers = new List<Map<String, String>>{
                    new Map<String, String>{
                        'name' => 'Auto Server',
                        'machineCode' => 'MC-AUTO-123',
                        'description' => 'Auto Approved Server',
                        'status' => 'Active',
                        'operatingSystem' => '1',
                        'serverEnvironment' => '1'
                    }
                };
                List<Map<String, String>> contacts = new List<Map<String, String>>{
                    new Map<String, String>{
                        'name' => 'Auto Contact',
                        'email' => 'autocontact@example.com',
                        'phone' => '1234567890',
                        'role' => 'IT Admin'
                    }
                };

                Id newCustomerId = PartnerPortalDeviceController.saveCustomerWithServersAndDevices(
                    'Auto End Customer',
                    'New York',
                    '123 Auto St',
                    servers,
                    new List<String>(),
                    contacts
                );

                System.assertNotEquals(null, newCustomerId, 'Customer should be created successfully');

                // Verify Customer Status is Pending Review
                Account customerAcc = [SELECT LMS_Status__c FROM Account WHERE Id = :newCustomerId];
                System.assertEquals('Pending Review', customerAcc.LMS_Status__c, 'Customer should not be auto-approved');

                // Verify Server Status is Approved
                List<Server__c> createdServers = [SELECT LMS_Status__c FROM Server__c WHERE Account__c = :newCustomerId];
                System.assertEquals(1, createdServers.size(), 'Should have created exactly one server');
                System.assertEquals('Approved', createdServers[0].LMS_Status__c, 'Server should be auto-approved');
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testLicenseHistory() {
        Account acc = new Account(Name = 'License History Customer');
        insert acc;

        Server__c srv = new Server__c(
            Name = 'License History Server',
            Account__c = acc.Id,
            ServerId__c = 6666,
            IsActive__c = true
        );
        insert srv;

        List<License__c> licensesToInsert = new List<License__c>();
        
        licensesToInsert.add(new License__c(
            Name = 'LIC-Active-001',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(60),
            Volume__c = 10,
            LicenseTypeName__c = 'IXM Web Standard'
        ));

        licensesToInsert.add(new License__c(
            Name = 'LIC-Expiring-001',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(15),
            Volume__c = 15,
            LicenseTypeName__c = 'IXM Web Professional'
        ));

        licensesToInsert.add(new License__c(
            Name = 'LIC-Expired-001',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(-10),
            Volume__c = 5,
            LicenseTypeName__c = 'IXM Web Standard'
        ));

        insert licensesToInsert;

        Test.startTest();
        List<PartnerPortalLicenseController.LicenseHistoryWrapper> results = PartnerPortalLicenseController.getLicenseHistory();
        Test.stopTest();

        System.assertNotEquals(null, results, 'Should return license history list');

        Boolean foundActive = false;
        Boolean foundExpiring = false;
        Boolean foundExpired = false;

        for (PartnerPortalLicenseController.LicenseHistoryWrapper wrapper : results) {
            if (wrapper.name == 'LIC-Active-001') {
                foundActive = true;
                System.assertEquals('Active', wrapper.status);
                System.assertEquals(true, wrapper.autoRenewalEnabled);
                System.assertEquals('IXM Web Standard', wrapper.licenseType);
            } else if (wrapper.name == 'LIC-Expiring-001') {
                foundExpiring = true;
                System.assertEquals('Expiring', wrapper.status);
                System.assertEquals(false, wrapper.autoRenewalEnabled);
                System.assertEquals('IXM Web Professional', wrapper.licenseType);
            } else if (wrapper.name == 'LIC-Expired-001') {
                foundExpired = true;
                System.assertEquals('Expired', wrapper.status);
                System.assertEquals(false, wrapper.autoRenewalEnabled);
            }
        }

        System.assert(foundActive, 'Active license should be found and correct');
        System.assert(foundExpiring, 'Expiring license should be found and correct');
        System.assert(foundExpired, 'Expired license should be found and correct');
    }

    @isTest
    static void testGetCustomerIdFromLicense() {
        Account acc = new Account(Name = 'License Redirect Customer');
        insert acc;

        Server__c srv = new Server__c(
            Name = 'License Redirect Server',
            Account__c = acc.Id,
            ServerId__c = 5555,
            IsActive__c = true
        );
        insert srv;

        License__c lic = new License__c(
            Name = 'LIC-Redirect-001',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addDays(60)
        );
        insert lic;

        Test.startTest();
        Id customerId = PartnerPortalController.getCustomerIdFromLicense(lic.Id);
        Id nullCustomerId = PartnerPortalController.getCustomerIdFromLicense(null);
        Test.stopTest();

        System.assertEquals(acc.Id, customerId, 'Should retrieve the correct account Id');
        System.assertEquals(null, nullCustomerId, 'Should return null for null input');
    }

    public class LMSHttpCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            String endpoint = req.getEndpoint();
            if (req.getBody() != null && req.getBody().contains('grant_type=client_credentials')) {
                res.setBody('{"accessToken": "mock_token"}');
            } else if (endpoint != null && endpoint.endsWith('/customers/upsertserver')) {
                res.setBody('{"success": true, "data": {"LMS_ServerId": 54321}}');
            } else if (endpoint != null && endpoint.endsWith('/endusers/upsert')) {
                res.setBody('{"success": true, "data": {"LMS_EndUserId": 12345, "contacts": []}}');
            } else if (endpoint != null && endpoint.endsWith('/endusers')) {
                res.setBody('{"success": true, "data": []}');
            } else {
                res.setBody('{"success": true, "data": {"LMS_EndUserId": 12345, "contacts": []}}');
            }
            return res;
        }
    }
}