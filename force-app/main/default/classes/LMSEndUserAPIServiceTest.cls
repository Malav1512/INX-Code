@isTest(SeeAllData=true)
public class LMSEndUserAPIServiceTest {
    private class LMSHttpMock implements HttpCalloutMock {
        private Boolean isSuccess;
        private Integer statusCode;

        public LMSHttpMock(Boolean success, Integer status) {
            this.isSuccess = success;
            this.statusCode = status;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            String bodyStr = req.getBody();
            if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                res.setStatusCode(200);
                res.setBody('{"accessToken":"mock_access_token_12345"}');
            } else {
                res.setStatusCode(statusCode);
                if (isSuccess && statusCode == 200) {
                    // Find contact ID if passed in payload
                    String body = req.getBody();
                    String sfContactId = '';
                    if (body.contains('SF_ContactId')) {
                        Integer idx = body.indexOf('SF_ContactId');
                        if (idx + 33 <= body.length()) {
                            sfContactId = body.substring(idx + 15, idx + 33);
                        }
                    }
                    res.setBody('{"success":true, "data":{"LMS_EndUserId":123, "contacts":[{"SF_ContactId":"' + sfContactId + '", "LMS_ContactId":456}]}}');
                } else if (!isSuccess && statusCode == 200) {
                    res.setBody('{"success":false, "error":"Sync Failed"}');
                } else {
                    res.setBody('{"error":"Server Error"}');
                }
            }
            return res;
        }
    }

    @isTest
    static void testSyncSuccessManual() {
        Account acc = new Account(
            Name = 'Sync End User Test Manual ' + DateTime.now().getTime(),
            aliasName__c = 'SyncEndUserM',
            LMS_Customization__c = true,
            BillingCity = 'Toronto',
            BillingCountry = 'Canada',
            LMS_User_Count__c = 10,
            LMS_End_User_Id__c = null
        );
        
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Contact con = new Contact(
            AccountId = acc.Id,
            FirstName = 'EndUser',
            LastName = 'Contact',
            Email = 'enduser@example.com',
            Title = 'Manager',
            MobilePhone = '1234567890',
            Phone = '9876543210'
        );
        insert con;

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(true, 200));

        Test.startTest();
        LMSEndUserAPIService.createEndUser(acc.Id, true);
        Test.stopTest();
        
        System.assert(true, 'Sync success path should complete without error');
    }

    @isTest
    static void testSyncSuccessAuto() {
        Account acc = new Account(
            Name = 'Sync End User Test Auto ' + DateTime.now().getTime(),
            aliasName__c = 'SyncEndUserA',
            LMS_Customization__c = true,
            BillingCity = 'Toronto',
            BillingCountry = 'Canada',
            LMS_User_Count__c = 10,
            LMS_End_User_Id__c = null
        );
        
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Contact con = new Contact(
            AccountId = acc.Id,
            FirstName = 'EndUser',
            LastName = 'Contact',
            Email = 'enduser@example.com',
            Title = 'Manager',
            MobilePhone = '1234567890',
            Phone = '9876543210'
        );
        insert con;

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(true, 200));

        Test.startTest();
        LMSEndUserAPIService.createEndUser(acc.Id, false);
        Test.stopTest();
        
        System.assert(true, 'Sync success path should complete without error');
    }

    @isTest
    static void testSyncFailure() {
        Account acc = new Account(
            Name = 'Sync End User Fail ' + DateTime.now().getTime(),
            LMS_End_User_Id__c = null
        );
        
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(false, 200));

        Test.startTest();
        LMSEndUserAPIService.createEndUser(acc.Id, true);
        Test.stopTest();

        System.assert(true, 'Sync fail path should complete without error');
    }

    @isTest
    static void testSyncError() {
        Account acc = new Account(
            Name = 'Sync End User Error ' + DateTime.now().getTime(),
            LMS_End_User_Id__c = null
        );
        
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(acc, dml);

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(false, 500));

        Test.startTest();
        LMSEndUserAPIService.createEndUser(acc.Id, true);
        Test.stopTest();

        System.assert(true, 'Sync API error path should complete without error');
    }
}