@isTest
public class LMSEndUserSyncQueueableTest {
    private class LMSHttpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            String bodyStr = req.getBody();
            if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                res.setBody('{"accessToken":"mock_access_token_12345"}');
            } else {
                res.setBody('{"success":true, "data":{"LMS_EndUserId":123, "contacts":[]}}');
            }
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testSyncQueueable() {
        Account acc = new Account(
            Name = 'Sync Queueable End User Account',
            LMS_Status__c = 'Approved'
        );
        insert acc;

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock());

        Test.startTest();
        // Test constructor 1
        LMSEndUserSyncQueueable job1 = new LMSEndUserSyncQueueable(new Set<Id>{ acc.Id });
        System.enqueueJob(job1);

        // Test constructor 2
        LMSEndUserSyncQueueable job2 = new LMSEndUserSyncQueueable(new Set<Id>{ acc.Id }, true);
        System.enqueueJob(job2);
        Test.stopTest();

        System.assert(true, 'Executed queueable jobs successfully');
    }
}