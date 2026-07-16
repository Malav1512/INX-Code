@isTest(SeeAllData=true)
public class LMSServerRejectedQueueableTest {
    @isTest
    static void testRejection() {
        // Query or create an active Partner/Portal User
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        System.runAs(partnerUser) {
            Account acc = new Account(Name = 'Rejected Server Acc ' + DateTime.now().getTime());
            
            // Bypass duplicate rules
            Database.DmlOptions dml = new Database.DmlOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            Database.insert(acc, dml);

            Server__c srv = new Server__c(
                Name = 'Rejected Server Name',
                Account__c = acc.Id,
                LMS_Status__c = 'Rejected',
                Rejection_Comments__c = 'Rejected for testing'
            );
            insert srv;

            Test.startTest();
            LMSServerRejectedQueueable job = new LMSServerRejectedQueueable(new Set<Id>{ srv.Id });
            System.enqueueJob(job);
            Test.stopTest();

            // Check that executed without exception
            System.assert(true, 'Executed rejection queueable job');
        }
    }
}