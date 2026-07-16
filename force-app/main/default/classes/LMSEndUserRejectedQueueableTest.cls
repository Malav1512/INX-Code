@isTest(SeeAllData=true)
public class LMSEndUserRejectedQueueableTest {
    @isTest
    static void testRejectionQueueable() {
        // Query or create an active partner user
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        System.runAs(partnerUser) {
            // Create an Account with Type = 'End User' and Rejection Comments
            Account acc = new Account(
                Name = 'Rejected End User Account ' + DateTime.now().getTime(),
                Type = 'End User',
                LMS_Status__c = 'Rejected',
                Rejection_Comments__c = 'Rejected for testing purposes'
            );
            
            // Bypass duplicate rules
            Database.DmlOptions dml = new Database.DmlOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            Database.insert(acc, dml);

            Test.startTest();
            // Execute queueable directly to bypass async delays
            LMSEndUserRejectedQueueable job = new LMSEndUserRejectedQueueable(new Set<Id>{ acc.Id });
            System.enqueueJob(job);
            Test.stopTest();

            // Verify Account was deleted
            System.assertEquals(0, [SELECT count() FROM Account WHERE Id = :acc.Id], 'Account should be deleted after rejection');
        }
    }
}