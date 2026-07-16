@isTest(SeeAllData=true)
public class LMSServerApiTest {
    
    private class ConfigurableMock implements HttpCalloutMock {
        private Boolean upsertSuccess;
        private Integer endusersStatusCode;
        private Boolean returnEmptyError;

        public ConfigurableMock(Boolean upsertSuccess, Integer endusersStatusCode) {
            this.upsertSuccess = upsertSuccess;
            this.endusersStatusCode = endusersStatusCode;
            this.returnEmptyError = false;
        }

        public ConfigurableMock(Boolean upsertSuccess, Integer endusersStatusCode, Boolean returnEmptyError) {
            this.upsertSuccess = upsertSuccess;
            this.endusersStatusCode = endusersStatusCode;
            this.returnEmptyError = returnEmptyError;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            String bodyStr = req.getBody();
            String endpoint = req.getEndpoint();
            
            if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                res.setStatusCode(200);
                res.setBody('{"accessToken":"mock_token"}');
            } else if (endpoint.contains('/api/v1/customers/upsertserver')) {
                if (upsertSuccess) {
                    res.setStatusCode(200);
                    res.setBody('{"success":true, "data":{"LMS_ServerId":789, "machineCode":"machinekey123", "machineKey":"machinekey123", "operatingSystem":10, "serverEnvironment":1, "serverEnviornment":1, "version":"1.0", "deviceCount":5, "isActive":true}}');
                } else {
                    res.setStatusCode(400);
                    if (returnEmptyError) {
                        res.setBody('{"success":false}');
                    } else {
                        res.setBody('{"success":false, "errorMessage":"Invalid machine code"}');
                    }
                }
            } else if (endpoint.contains('/api/v1/endusers')) {
                res.setStatusCode(endusersStatusCode);
                if (endusersStatusCode == 200) {
                    res.setBody('{"success":true, "data":[{"LMS_EndUserId":123, "servers":[{"LMS_ServerId":789, "licenses":[{"moduleId":1, "moduleName":"Test Module", "licenseKey":"key123", "volume":10, "licenseTypeName":"Sub"}]}]}]}');
                } else {
                    res.setBody('{"success":false, "errorMessage":"Endusers failed"}');
                }
            } else {
                res.setStatusCode(200);
                res.setBody('{"success":true}');
            }
            return res;
        }
    }

    @isTest
    static void testCreateServerSuccess() {
        Account acc = new Account(
            Name = 'LMS Api Test Account ' + DateTime.now().getTime(),
            aliasName__c = 'lmsapi'
        );
        
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Server__c serv = new Server__c(
            Name = 'LMS Api Test Server',
            Account__c = acc.Id,
            MachineKey__c = 'machinekey123',
            Description__c = 'LMS Test Description',
            ServerEnvironment__c = '1',
            OperatingSystem__c = '10'
        );
        insert serv;

        Test.setMock(HttpCalloutMock.class, new ConfigurableMock(true, 200));

        Test.startTest();
        LMSServerApi.createServer(serv.Id, true);
        LMSServerApi.createServer(serv.Id, false);
        Test.stopTest();

        Server__c updatedServer = [SELECT ServerId__c, MachineKey__c, OperatingSystem__c, ServerEnvironment__c, Version__c, DeviceCount__c, IsActive__c FROM Server__c WHERE Id = :serv.Id];
        System.assertEquals(789, updatedServer.ServerId__c, 'ServerId should be updated from response');
        System.assertEquals('machinekey123', updatedServer.MachineKey__c, 'MachineKey should be updated');
        System.assertEquals('10', updatedServer.OperatingSystem__c, 'OS should be updated');
        System.assertEquals('1', updatedServer.ServerEnvironment__c, 'Env should be updated');
        System.assertEquals('1.0', updatedServer.Version__c, 'Version should be updated');
        System.assertEquals(5, updatedServer.DeviceCount__c, 'DeviceCount should be updated');
        System.assertEquals(true, updatedServer.IsActive__c, 'IsActive should be updated');
    }

    @isTest
    static void testCreateServerPartnerContext() {
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();
        
        if (partnerUser.AccountId != null) {
            Profile communityProfile = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];
            Contact con2 = new Contact(LastName = 'PartnerContact2', AccountId = partnerUser.AccountId, Email = 'partnercon2@example.com');
            insert con2;
            
            User portalUser2 = new User(
                Alias = 'partts2',
                Email = 'partnercon2@example.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PartnerLastName2',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = communityProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'partneruser2' + DateTime.now().getTime() + '@example.com',
                ContactId = con2.Id
            );
            insert portalUser2;
        }

        Account acc;
        Server__c serv;
        Partner_Enduser_Relationship__c rel;

        System.runAs(partnerUser) {
            acc = new Account(
                Name = 'Partner End User ' + DateTime.now().getTime(),
                aliasName__c = 'prtner'
            );
            Database.DmlOptions dml = new Database.DmlOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            Database.insert(acc, dml);

            serv = new Server__c(
                Name = 'Partner Server',
                Account__c = acc.Id,
                MachineKey__c = 'partnerkey123',
                ServerEnvironment__c = '1',
                OperatingSystem__c = '10'
            );
            insert serv;

            if (partnerUser.AccountId != null) {
                rel = new Partner_Enduser_Relationship__c(
                    Partner_Account__c = partnerUser.AccountId,
                    End_User_Account__c = acc.Id,
                    LMS_Status__c = 'Pending Review',
                    Partner_CID__c = 'partner-cid-123'
                );
                insert rel;
            }
        }

        Test.setMock(HttpCalloutMock.class, new ConfigurableMock(true, 200));

        Test.startTest();
        LMSServerApi.createServer(serv.Id, true);
        Test.stopTest();

        if (rel != null) {
            Partner_Enduser_Relationship__c updatedRel = [
                SELECT LMS_Status__c 
                FROM Partner_Enduser_Relationship__c 
                WHERE Id = :rel.Id
            ];
            System.assertEquals('Approved', updatedRel.LMS_Status__c, 'Relationship status should be updated to Approved');
        }
    }

    @isTest
    static void testCreateServerFailures() {
        Account acc = new Account(
            Name = 'LMS Api Test Account ' + DateTime.now().getTime(),
            aliasName__c = 'lmsapi'
        );
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Server__c serv = new Server__c(
            Name = 'LMS Api Test Server',
            Account__c = acc.Id,
            MachineKey__c = 'machinekey123',
            ServerEnvironment__c = '1',
            OperatingSystem__c = '10'
        );
        insert serv;

        Test.startTest();
        // 1. Mock failure on upsertserver with error message
        Test.setMock(HttpCalloutMock.class, new ConfigurableMock(false, 200, false));
        LMSServerApi.createServer(serv.Id, true);

        // 2. Mock failure on upsertserver with empty error message
        Test.setMock(HttpCalloutMock.class, new ConfigurableMock(false, 200, true));
        LMSServerApi.createServer(serv.Id, true);

        // 3. Mock success on upsertserver but non-200 on endusers
        Test.setMock(HttpCalloutMock.class, new ConfigurableMock(true, 500));
        LMSServerApi.createServer(serv.Id, true);

        Test.stopTest();
    }
}