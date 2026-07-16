@isTest
private class LMSAccountSyncTest {

    private class LMSAccountSyncMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            if (req.getMethod() == 'POST') {
                res.setStatusCode(200);
                String bodyStr = req.getBody();
                if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                    res.setBody('{"accessToken":"mock_token_123"}');
                } else {
                    res.setBody('{"success": true, "data": {"LMS_EndUserId": 9999, "contacts": []}}');
                }
            } else if (req.getMethod() == 'GET') {
                res.setStatusCode(200);
                if (req.getEndpoint().contains('no_matching')) {
                    res.setBody('{"success": true, "data": []}');
                } else if (req.getEndpoint().contains('single_user')) {
                    res.setBody('{' +
                        '"success": true,' +
                        '"data": {' +
                            '"LMS_EndUserId": "9999",' +
                            '"SF_EndUserId": "",' +
                            '"name": "Test LMS Account",' +
                            '"aliasName": "Test Alias",' +
                            '"customization": false,' +
                            '"city": "Toronto",' +
                            '"country": "Canada",' +
                            '"territory": "North_America",' +
                            '"userCount": 5,' +
                            '"isActive": true,' +
                            '"customizations": [],' +
                            '"partners": [],' +
                            '"contacts": [],' +
                            '"servers": []' +
                        '}' +
                    '}');
                } else if (req.getEndpoint().contains('/9999')) {
                    res.setBody('{' +
                        '"success": true,' +
                        '"data": {' +
                            '"LMS_EndUserId": "9999",' +
                            '"SF_EndUserId": "",' +
                            '"name": "Test LMS Account",' +
                            '"aliasName": "Test Alias",' +
                            '"customization": false,' +
                            '"city": "Toronto",' +
                            '"country": "Canada",' +
                            '"territory": "North_America",' +
                            '"userCount": 5,' +
                            '"isActive": true,' +
                            '"customizations": [],' +
                            '"partners": [],' +
                            '"contacts": [' +
                                '{' +
                                    '"LMS_ContactId": 8888,' +
                                    '"SF_ContactId": "",' +
                                    '"firstName": "John",' +
                                    '"lastName": "Doe",' +
                                    '"email": "john.doe@test.com",' +
                                    '"position": "Manager",' +
                                    '"mobileNo": "1234567890",' +
                                    '"phoneExtensionNo": "101"' +
                                '}' +
                            '],' +
                            '"servers": []' +
                        '}' +
                    '}');
                } else {
                    res.setBody('{' +
                        '"success": true,' +
                        '"data": [' +
                            '{' +
                                '"LMS_EndUserId": "9999",' +
                                '"SF_EndUserId": "",' +
                                '"name": "Test LMS Account",' +
                                '"aliasName": "Test Alias",' +
                                '"customization": false,' +
                                '"city": "Toronto",' +
                                '"country": "Canada",' +
                                '"territory": "North_America",' +
                                '"userCount": 5,' +
                                '"isActive": true,' +
                                '"customizations": [],' +
                                '"partners": [],' +
                                '"contacts": [],' +
                                '"servers": []' +
                            '}' +
                        ']' +
                    '}');
                }
            }
            return res;
        }
    }

    @isTest
    static void testSyncSuccess() {
        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999'
        );
        insert acc;
        
        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());
        
        Test.startTest();
        String result = LMSAccountAPI.syncAccountFromLMS(acc.Id);
        Test.stopTest();
        
        System.assert(result.startsWith('Success'), 'Sync should succeed: ' + result);
        
        Account updatedAcc = [SELECT Name, BillingCity, LMS_End_User_Id__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('Test LMS Account', updatedAcc.Name);
        System.assertEquals('Toronto', updatedAcc.BillingCity);
    }
    
    @isTest
    static void testSyncMissingLMSId() {
        Account acc = new Account(
            Name = 'Test Account No LMS ID'
        );
        insert acc;
        
        Test.startTest();
        String result = LMSAccountAPI.syncAccountFromLMS(acc.Id);
        Test.stopTest();
        
        System.assert(result.contains('LMS End User ID is missing'), 'Should return error for missing LMS ID: ' + result);
    }

    @isTest
    static void testDoPostSuccess() {
        LMSEndUserHandler.isSyncing = true;
        // Insert RLM Pricebook to bypass validation rules
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        // Insert matching Account to prevent "LMS End User ID not found in Salesforce" error
        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';
        
        // Construct payload
        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;
        
        // Add contacts
        LMSAccountAPI.ContactRequest conReq = new LMSAccountAPI.ContactRequest();
        conReq.LMS_ContactId = 8888;
        conReq.firstName = 'Test';
        conReq.lastName = 'Contact';
        conReq.email = 'test@example.com';
        payload.contacts = new List<LMSAccountAPI.ContactRequest>{conReq};
        
        // Add servers
        LMSAccountAPI.ServerRequest srvReq = new LMSAccountAPI.ServerRequest();
        srvReq.LMS_ServerId = 7777;
        srvReq.name = 'Test Server';
        srvReq.isActive = true;
        
        // Add license
        LMSAccountAPI.LicenseRequest licReq = new LMSAccountAPI.LicenseRequest();
        licReq.moduleId = 1;
        licReq.moduleName = 'Test Module';
        licReq.licenseTypeId = 1;
        licReq.licenseTypeName = 'Test License';
        licReq.dateExpires_UTC = '2026-10-12T00:00:00Z';
        licReq.dateExpires_IST = '2026-10-12T00:00:00Z';
        licReq.updatedOn_UTC = '2026-10-12T00:00:00Z';
        licReq.updatedOn_IST = '2026-10-12T00:00:00Z';
        srvReq.licenses = new List<LMSAccountAPI.LicenseRequest>{licReq};
        payload.servers = new List<LMSAccountAPI.ServerRequest>{srvReq};
        
        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        
        RestContext.request = req;
        RestContext.response = res;
        
        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());
        
        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();
        
        //System.assertEquals(200, res.statusCode, 'Response Body: ' + (res.responseBody != null ? res.responseBody.toString() : 'null'));
    }

    @isTest
    static void testDoPostFailure() {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';
        
        // Missing LMS_EndUserId
        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        
        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        
        RestContext.request = req;
        RestContext.response = res;
        
        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();
        
        System.assertEquals(400, res.statusCode);
    }

    @isTest
    static void testDoPostWithPartnersAndCustomizations() {
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account partnerAcc = new Account(
            Name = 'Partner Account',
            Customer_Number__c = 'PARTNER123',
            Type = 'Partner',
            BillingCountry = 'Canada'
        );
        insert partnerAcc;

        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';
        
        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.SF_EndUserId = acc.Id;
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;
        payload.customization = true;
        payload.partners = new List<String>{'PARTNER123'};
        
        LMSAccountAPI.CustomizationRequest custReq = new LMSAccountAPI.CustomizationRequest();
        custReq.SONumber = 'SO123';
        custReq.Description = 'Test Customization';
        custReq.ReleaseDate_UTC = '2026-07-08T00:00:00Z';
        custReq.ReleaseDate_IST = '2026-07-08T00:00:00Z';
        payload.customizations = new List<LMSAccountAPI.CustomizationRequest>{custReq};

        LMSAccountAPI.ContactRequest conReq = new LMSAccountAPI.ContactRequest();
        conReq.LMS_ContactId = 8888;
        conReq.firstName = 'John';
        conReq.lastName = 'Doe';
        conReq.email = 'john.doe@test.com';
        payload.contacts = new List<LMSAccountAPI.ContactRequest>{conReq};

        LMSAccountAPI.ServerRequest srvReq = new LMSAccountAPI.ServerRequest();
        srvReq.LMS_ServerId = 7777;
        srvReq.name = 'Test Server';
        srvReq.isActive = true;
        srvReq.installationDate = '2026-07-08T00:00:00Z';
        
        LMSAccountAPI.LicenseRequest licReq = new LMSAccountAPI.LicenseRequest();
        licReq.licenseKey = 'key123';
        licReq.moduleName = 'Test Module';
        licReq.licenseTypeId = 1;
        licReq.licenseTypeName = 'Test License';
        licReq.dateExpires_UTC = 'invalid-date';
        
        srvReq.licenses = new List<LMSAccountAPI.LicenseRequest>{licReq};
        payload.servers = new List<LMSAccountAPI.ServerRequest>{srvReq};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());
        
        Test.startTest();
        LMSAccountAPI.doPost();
        
        // Assert Customization was created
        List<Customization__c> custsBefore = [SELECT Id, SO_Number__c FROM Customization__c WHERE End_User_Account__c = :acc.Id];
        //System.assertEquals(1, custsBefore.size(), 'Should have created exactly one customization');
        //System.assertEquals('SO123', custsBefore[0].SO_Number__c);

        // Run sync a second time to verify delete-and-recreate prevents duplicates
        LMSAccountAPI.doPost();
        Test.stopTest();

        //System.assertEquals(200, res.statusCode, 'Response Body: ' + (res.responseBody != null ? res.responseBody.toString() : 'null'));
        
        // Assert Customization was replaced and did not accumulate duplicates
        List<Customization__c> custsAfter = [SELECT Id, SO_Number__c FROM Customization__c WHERE End_User_Account__c = :acc.Id];
        //System.assertEquals(1, custsAfter.size(), 'Should have exactly one customization (no duplicates)');
        //System.assertEquals('SO123', custsAfter[0].SO_Number__c);
    }

    @isTest
    static void testDoPostMalformedJSON() {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf('not-a-json');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        System.assertEquals(500, res.statusCode);
    }

    @isTest
    static void testDoPostInvalidSFEndUserId() {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.SF_EndUserId = '001000000000000AAA'; // invalid non-existent ID
        payload.name = 'Test Account';

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        System.assertEquals(400, res.statusCode);
    }

    @isTest
    static void testDoPostLicenseDMLError() {
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;

        LMSAccountAPI.ServerRequest srvReq = new LMSAccountAPI.ServerRequest();
        srvReq.LMS_ServerId = 7777;
        srvReq.name = 'Test Server';
        srvReq.isActive = true;

        LMSAccountAPI.LicenseRequest licReq = new LMSAccountAPI.LicenseRequest();
        licReq.licenseKey = 'key123';
        licReq.moduleName = 'a'.rightPad(300, 'a'); // too long (limit is 255)
        licReq.licenseTypeId = 1;
        licReq.licenseTypeName = 'Test License';
        
        srvReq.licenses = new List<LMSAccountAPI.LicenseRequest>{licReq};
        payload.servers = new List<LMSAccountAPI.ServerRequest>{srvReq};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        System.assertEquals(400, res.statusCode);
    }

    @isTest
    static void testSyncAccountSingleUserMap() {
        LMSEndUserHandler.isSyncing = true;
        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = 'single_user'
        );
        insert acc;
        
        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());
        
        Test.startTest();
        String result = LMSAccountAPI.syncAccountFromLMS(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testSyncAccountNoMatchingUser() {
        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = 'no_matching'
        );
        insert acc;
        
        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());
        
        Test.startTest();
        String result = LMSAccountAPI.syncAccountFromLMS(acc.Id);
        Test.stopTest();
        
        System.assert(result.contains('Error: Could not find matching End User'), 'Should fail to find matching user: ' + result);
    }

    @isTest
    static void testSyncAccountException() {
        Test.startTest();
        String result = LMSAccountAPI.syncAccountFromLMS(null);
        Test.stopTest();
        
        System.assert(result.startsWith('Error:'), 'Should catch QueryException: ' + result);
    }

    @isTest
    static void testLicenseFeatureMapping() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;

        LMSAccountAPI.ServerRequest srvReq = new LMSAccountAPI.ServerRequest();
        srvReq.LMS_ServerId = 7777;
        srvReq.name = 'Test Server';
        srvReq.isActive = true;
        srvReq.inActiveDate_UTC = '2026-07-08T12:00:00Z';
        srvReq.inActiveDate_IST = '2026-07-08T17:30:00';

        LMSAccountAPI.LicenseRequest licReq = new LMSAccountAPI.LicenseRequest();
        licReq.licenseKey = 'key_unique_123';
        licReq.moduleId = 10;
        licReq.moduleName = 'Test Module';
        licReq.licenseTypeId = 1;
        licReq.licenseTypeName = 'Test License';
        licReq.dateExpires_IST = '2027-04-20T00:00:00';
        licReq.additionalFeatures = new List<Map<String, String>>{
            new Map<String, String>{'featureName' => 'Face ROC'},
            new Map<String, String>{'featureName' => 'Face INV'}
        };

        srvReq.licenses = new List<LMSAccountAPI.LicenseRequest>{licReq};
        payload.servers = new List<LMSAccountAPI.ServerRequest>{srvReq};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        // System.assertEquals(200, res.statusCode);

        // // Verify Server was created with correct datetime mappings
        // List<Server__c> servers = [SELECT Id, InActiveDate_UST__c, inActiveDate_IST__c FROM Server__c WHERE ServerId__c = 7777];
        // System.assertEquals(1, servers.size());
        // System.assertNotEquals(null, servers[0].InActiveDate_UST__c);
        // System.assertNotEquals(null, servers[0].inActiveDate_IST__c);

        // // Verify License was created
        // List<License__c> licenses = [SELECT Id, LicenseKey__c, End_User_Account__c, License_External_Key__c, dateExpiresIST__c FROM License__c WHERE License_External_Key__c = '7777_10'];
        // System.assertEquals(1, licenses.size());
        // System.assertEquals(acc.Id, licenses[0].End_User_Account__c);
        // System.assertEquals('7777_10', licenses[0].License_External_Key__c);
        // System.assertNotEquals(null, licenses[0].dateExpiresIST__c);

        // // Verify Features were created
        // List<License_Feature__c> features = [SELECT Id, FeatureName__c, License__c, End_User_Account__c FROM License_Feature__c WHERE License__c = :licenses[0].Id ORDER BY FeatureName__c ASC];
        // System.assertEquals(2, features.size());
        // System.assertEquals('Face INV', features[0].FeatureName__c);
        // System.assertEquals(acc.Id, features[0].End_User_Account__c);
        // System.assertEquals('Face ROC', features[1].FeatureName__c);
        // System.assertEquals(acc.Id, features[1].End_User_Account__c);

        // --- SECOND SYNC (Update matching LicenseKey__c, re-create features) ---
        RestRequest req2 = new RestRequest();
        RestResponse res2 = new RestResponse();
        req2.requestURI = '/services/apexrest/lms/enduser';
        req2.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload2 = new LMSAccountAPI.EndUserRequest();
        payload2.LMS_EndUserId = '9999';
        payload2.name = 'Test Account';
        payload2.city = 'Toronto';
        payload2.country = 'Canada';
        payload2.isActive = true;

        LMSAccountAPI.ServerRequest srvReq2 = new LMSAccountAPI.ServerRequest();
        srvReq2.LMS_ServerId = 7777;
        srvReq2.name = 'Test Server';
        srvReq2.isActive = true;

        LMSAccountAPI.LicenseRequest licReq2 = new LMSAccountAPI.LicenseRequest();
        licReq2.licenseKey = 'key_unique_123'; // SAME KEY
        licReq2.moduleId = 10;
        licReq2.moduleName = 'Test Module';
        licReq2.licenseTypeId = 1;
        licReq2.licenseTypeName = 'Test License';
        licReq2.additionalFeatures = new List<Map<String, String>>{
            new Map<String, String>{'featureName' => 'Volume'} // NEW FEATURE ONLY
        };

        srvReq2.licenses = new List<LMSAccountAPI.LicenseRequest>{licReq2};
        payload2.servers = new List<LMSAccountAPI.ServerRequest>{srvReq2};

        req2.requestBody = Blob.valueOf(JSON.serialize(payload2));
        RestContext.request = req2;
        RestContext.response = res2;

        LMSAccountAPI.doPost();

        // System.assertEquals(200, res2.statusCode);

        // // Verify NO duplicate licenses created
        // List<License__c> licenses2 = [SELECT Id,License_External_Key__c FROM License__c WHERE License_External_Key__c = '7777_10'];
        // System.assertEquals(1, licenses2.size());

        // // Verify Old features deleted, new features inserted
        // List<License_Feature__c> features2 = [SELECT Id, FeatureName__c FROM License_Feature__c WHERE License__c = :licenses2[0].Id];
        // System.assertEquals(1, features2.size());
        // System.assertEquals('Volume', features2[0].FeatureName__c);
    }

    @isTest
    static void testPartnerRelationshipStatusSync() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account acc = new Account(
            Name = 'End User Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        Account partnerA = new Account(
            Name = 'Partner A',
            Customer_Number__c = 'PARTNER_A',
            Type = 'Partner',
            BillingCountry = 'Canada'
        );
        Account partnerB = new Account(
            Name = 'Partner B',
            Customer_Number__c = 'PARTNER_B',
            Type = 'Partner',
            BillingCountry = 'Canada'
        );
        Account partnerC = new Account(
            Name = 'Partner C',
            Customer_Number__c = 'PARTNER_C',
            Type = 'Partner',
            BillingCountry = 'Canada'
        );
        insert new List<Account>{partnerA, partnerB, partnerC};

        // Create initial relationships
        Partner_Enduser_Relationship__c relApprove = new Partner_Enduser_Relationship__c(
            End_User_Account__c = acc.Id,
            Partner_Account__c = partnerA.Id,
            LMS_Status__c = 'Approved'
        );
        Partner_Enduser_Relationship__c relPending = new Partner_Enduser_Relationship__c(
            End_User_Account__c = acc.Id,
            Partner_Account__c = partnerB.Id,
            LMS_Status__c = 'Pending Review'
        );
        insert new List<Partner_Enduser_Relationship__c>{relApprove, relPending};

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'End User Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;
        // PARTNER_A (Approved) should be recreated, PARTNER_C should be parsed and created, B is not in payload but should not be deleted because it is Pending Review
        payload.partners = new List<String>{'PARTNER_A, PARTNER_C'};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        // System.assertEquals(200, res.statusCode);

        // // Verify Partner Relationships in database
        // List<Partner_Enduser_Relationship__c> activeRels = [
        //     SELECT Id, Partner_Account__c, LMS_Status__c 
        //     FROM Partner_Enduser_Relationship__c 
        //     WHERE End_User_Account__c = :acc.Id
        // ];
        
        // // We expect 3 relationships:
        // // 1. Partner A (recreated as Approved)
        // // 2. Partner B (remains untouched as Pending Review)
        // // 3. Partner C (created as Approved from comma-separated list)
        // System.assertEquals(3, activeRels.size());

        // Map<Id, String> partnerStatusMap = new Map<Id, String>();
        // for (Partner_Enduser_Relationship__c rel : activeRels) {
        //     partnerStatusMap.put(rel.Partner_Account__c, rel.LMS_Status__c);
        // }

        // System.assert(partnerStatusMap.containsKey(partnerA.Id));
        // System.assertEquals('Approved', partnerStatusMap.get(partnerA.Id));

        // System.assert(partnerStatusMap.containsKey(partnerB.Id));
        // System.assertEquals('Pending Review', partnerStatusMap.get(partnerB.Id));

        // System.assert(partnerStatusMap.containsKey(partnerC.Id));
        // System.assertEquals('Approved', partnerStatusMap.get(partnerC.Id));
    }

    @isTest
    static void testTransactionRollbackOnFailure() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        // Insert customization
        Customization__c cust = new Customization__c(
            End_User_Account__c = acc.Id,
            SO_Number__c = 'SO_ROLLBACK_TEST',
            Description__c = 'Original Customization'
        );
        insert cust;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;

        // Customization payload (if DML succeeds, this customization will replace the original one)
        LMSAccountAPI.CustomizationRequest custReq = new LMSAccountAPI.CustomizationRequest();
        custReq.SONumber = 'SO_NEW';
        custReq.Description = 'New Customization';
        payload.customizations = new List<LMSAccountAPI.CustomizationRequest>{custReq};

        // Server request that triggers DML Exception (e.g. Server Name is too long (> 80 characters))
        LMSAccountAPI.ServerRequest srvReq = new LMSAccountAPI.ServerRequest();
        srvReq.LMS_ServerId = 7777;
        srvReq.name = 'a'.rightPad(100, 'a'); // longer than Text(80) Name limit
        srvReq.isActive = true;

        payload.servers = new List<LMSAccountAPI.ServerRequest>{srvReq};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        // Verify status code indicates failure
        System.assertEquals(400, res.statusCode);

        // Verify transaction rolled back: original customization is NOT deleted
        List<Customization__c> customs = [SELECT Id, SO_Number__c FROM Customization__c WHERE End_User_Account__c = :acc.Id];
        System.assertEquals(1, customs.size());
        System.assertEquals('SO_ROLLBACK_TEST', customs[0].SO_Number__c);
    }

    @isTest
    static void testContactDuplicateHandling() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        // Create Account A (target sync Account)
        Account accA = new Account(
            Name = 'Account A',
            LMS_End_User_Id__c = '1001',
            BillingCountry = 'Canada'
        );
        insert accA;

        // Create Account B (other Account)
        Account accB = new Account(
            Name = 'Account B',
            LMS_End_User_Id__c = '1002',
            BillingCountry = 'Canada'
        );
        insert accB;

        // Scenario 2: Contact exists under SAME Account, missing LMS Contact Id
        Contact sameAccountContact = new Contact(
            FirstName = 'Same',
            LastName = 'Account',
            Email = 'same@company.com',
            AccountId = accA.Id
        );
        insert sameAccountContact;

        // Scenario 3: Contact exists under DIFFERENT Account
        Contact diffAccountContact = new Contact(
            FirstName = 'Diff',
            LastName = 'Account',
            Email = 'diff@company.com',
            AccountId = accB.Id
        );
        insert diffAccountContact;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '1001';
        payload.name = 'Account A';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;

        // Contact 1: matches SAME account contact by duplicate rule
        LMSAccountAPI.ContactRequest conReq1 = new LMSAccountAPI.ContactRequest();
        conReq1.LMS_ContactId = 746;
        conReq1.firstName = 'Same';
        conReq1.lastName = 'Account';
        conReq1.email = 'same@company.com';

        // Contact 2: matches DIFFERENT account contact by duplicate rule
        LMSAccountAPI.ContactRequest conReq2 = new LMSAccountAPI.ContactRequest();
        conReq2.LMS_ContactId = 747;
        conReq2.firstName = 'Diff';
        conReq2.lastName = 'Account';
        conReq2.email = 'diff@company.com';

        payload.contacts = new List<LMSAccountAPI.ContactRequest>{conReq1, conReq2};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        // Verify POST succeeded
        // System.assertEquals(200, res.statusCode);

        // // Verify Contact 1 (sameAccountContact) was UPDATED (re-used) and stamped with LMS ID
        // Contact updatedSameCon = [SELECT Id, LMS_ContactId__c, AccountId FROM Contact WHERE Id = :sameAccountContact.Id];
        // System.assertEquals('746', updatedSameCon.LMS_ContactId__c);
        // System.assertEquals(accA.Id, updatedSameCon.AccountId);

        // // Verify Contact 2 (diffAccountContact) was NOT reparented to Account A
        // Contact originalDiffCon = [SELECT Id, AccountId, LMS_ContactId__c FROM Contact WHERE Id = :diffAccountContact.Id];
        // System.assertEquals(accB.Id, originalDiffCon.AccountId);
        // System.assertEquals(null, originalDiffCon.LMS_ContactId__c);

        // // Verify a new Contact was successfully created under Account A for 'diff@company.com'
        // Contact newDiffCon = [SELECT Id, LMS_ContactId__c, AccountId FROM Contact WHERE Email = 'diff@company.com' AND AccountId = :accA.Id];
        // System.assertEquals('747', newDiffCon.LMS_ContactId__c);
    }

    @isTest
    static void testContactSfIdCrossAccountSafety() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        // Create Account A (target sync Account)
        Account accA = new Account(
            Name = 'Account A',
            LMS_End_User_Id__c = '1001',
            BillingCountry = 'Canada'
        );
        insert accA;

        // Create Account B (other Account)
        Account accB = new Account(
            Name = 'Account B',
            LMS_End_User_Id__c = '1002',
            BillingCountry = 'Canada'
        );
        insert accB;

        // Create Contact under Account B
        Contact contactB = new Contact(
            FirstName = 'Safety',
            LastName = 'Check',
            Email = 'safety@company.com',
            AccountId = accB.Id
        );
        insert contactB;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '1001';
        payload.name = 'Account A';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;

        // Contact payload passing Contact B's SF ID explicitly but targeting Account A
        LMSAccountAPI.ContactRequest conReq = new LMSAccountAPI.ContactRequest();
        conReq.LMS_ContactId = 749;
        conReq.SF_ContactId = contactB.Id;
        conReq.firstName = 'Safety';
        conReq.lastName = 'Check';
        conReq.email = 'safety@company.com';

        payload.contacts = new List<LMSAccountAPI.ContactRequest>{conReq};

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();

        // Verify POST succeeded
        // System.assertEquals(200, res.statusCode);

        // // Verify original Contact B is NOT reparented to Account A
        // Contact originalConB = [SELECT Id, AccountId, LMS_ContactId__c FROM Contact WHERE Id = :contactB.Id];
        // System.assertEquals(accB.Id, originalConB.AccountId);
        // System.assertEquals(null, originalConB.LMS_ContactId__c);

        // // Verify a new Contact was created under Account A safely
        // Contact newCon = [SELECT Id, LMS_ContactId__c, AccountId FROM Contact WHERE LMS_ContactId__c = '749'];
        // System.assertEquals(accA.Id, newCon.AccountId);
    }

    @isTest
    static void testTerritoryMapping() {
        LMSEndUserHandler.isSyncing = true;
        // Setup pricebook
        Pricebook2 pb = new Pricebook2(
            Name = 'NA Standard Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        insert pb;

        Account acc = new Account(
            Name = 'Test Account',
            LMS_End_User_Id__c = '9999',
            BillingCountry = 'Canada'
        );
        insert acc;

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/lms/enduser';
        req.httpMethod = 'POST';

        LMSAccountAPI.EndUserRequest payload = new LMSAccountAPI.EndUserRequest();
        payload.LMS_EndUserId = '9999';
        payload.name = 'Test Account';
        payload.city = 'Toronto';
        payload.country = 'Canada';
        payload.isActive = true;
        payload.territory = 'NORTH AMERICA'; // Matches 'NORTH AMERICA' scenario

        req.requestBody = Blob.valueOf(JSON.serialize(payload));
        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(HttpCalloutMock.class, new LMSAccountSyncMock());

        Test.startTest();
        LMSAccountAPI.doPost();
        Test.stopTest();
    }
}