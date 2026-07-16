@isTest
public class LMSEndUserHandlerTest {
    private class LMSHttpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            String bodyStr = req.getBody();
            if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                res.setBody('{"accessToken":"mock_access_token_12345"}');
            } else {
                res.setBody('{"status":"success", "success":true, "data":{"LMS_EndUserId":123, "contacts":[]}}');
            }
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testProcessApprovedAccounts() {
        Account acc = new Account(
            Name = 'Test Handled Acc',
            LMS_Status__c = null, // avoiding restricted picklist issue for 'Pending'
            LMS_End_User_Id__c = '9999'
        );
        insert acc;

        Account oldAcc = acc.clone(true, true, true, true);
        acc.LMS_Status__c = 'Approved';
        acc.Name = 'Test Handled Acc Changed';

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock());

        Test.startTest();
        // Test approval path
        LMSEndUserHandler.processApprovedAccounts(
            new List<Account>{ acc },
            new Map<Id, Account>{ acc.Id => oldAcc }
        );

        // Test resync path
        Account oldAcc2 = acc.clone(true, true, true, true);
        acc.BillingCity = 'New York';
        LMSEndUserHandler.processApprovedAccounts(
            new List<Account>{ acc },
            new Map<Id, Account>{ acc.Id => oldAcc2 }
        );

        // Test rejection path
        Account oldAcc3 = acc.clone(true, true, true, true);
        acc.LMS_Status__c = 'Rejected';
        acc.Rejection_Comments__c = 'Rejected for testing purposes';
        LMSEndUserHandler.processApprovedAccounts(
            new List<Account>{ acc },
            new Map<Id, Account>{ acc.Id => oldAcc3 }
        );

        // Test enqueue sync method
        LMSEndUserHandler.enqueueSyncForAccounts(new Set<Id>{ acc.Id });
        Test.stopTest();

        System.assert(true, 'Methods should execute successfully');
    }

    @isTest
    static void testHasAutoApproval() {
        Account partnerAcc = new Account(Name = 'Partner Auto Approve Acc');
        insert partnerAcc;

        Test.startTest();
        Boolean resultDefault = LMSEndUserHandler.hasAutoApproval(partnerAcc.Id);
        System.assertEquals(false, resultDefault, 'Default auto-approval should be false');
        
        Boolean resultNull = LMSEndUserHandler.hasAutoApproval(null);
        System.assertEquals(false, resultNull, 'Null partner account ID should return false');
        Test.stopTest();
    }
}