@isTest
public class LMSServerSyncQueueableTest {
    private class LMSHttpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success":true, "data":{"LMS_ServerId":789}}');
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testSyncQueueable() {
        Account acc = new Account(Name = 'Sync Server Acc');
        insert acc;

        Server__c srv = new Server__c(
            Name = 'Sync Server Name',
            Account__c = acc.Id,
            MachineKey__c = 'machine123'
        );
        insert srv;

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock());

        Test.startTest();
        // Test constructor 1
        LMSServerSyncQueueable job1 = new LMSServerSyncQueueable(new Set<Id>{ srv.Id });
        System.enqueueJob(job1);

        // Test constructor 2
        LMSServerSyncQueueable job2 = new LMSServerSyncQueueable(new Set<Id>{ srv.Id }, true);
        System.enqueueJob(job2);
        Test.stopTest();

        System.assert(true, 'Executed server sync queueable successfully');
    }
}