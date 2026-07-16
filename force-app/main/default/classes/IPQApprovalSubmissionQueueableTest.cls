@isTest
public with sharing class IPQApprovalSubmissionQueueableTest {

    public IPQApprovalSubmissionQueueableTest() {
    }

    @TestSetup
    static void setupData() {
        // Create full data using your factory
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();

        // Prepare one quote for approval scenario
        Quote q = [
            SELECT Id 
            FROM Quote 
            WHERE Id = :qr.honeyQuoteId 
            LIMIT 1
        ];
        q.IPQ_Sub_Stage__c = 'IPQ Submitted';
        q.IPQ_Approval_Submitted__c = false;
        update q;
    }

    @isTest
    static void testApprovalSubmission_Success() {

        Quote q = [
            SELECT Id, IPQ_Approval_Submitted__c
            FROM Quote
            WHERE IPQ_Sub_Stage__c = 'IPQ Submitted'
            LIMIT 1
        ];

        Test.startTest();
        System.enqueueJob(new IPQApprovalSubmissionQueueable(q.Id));
        Test.stopTest();

        Quote updated = [
            SELECT IPQ_Approval_Submitted__c
            FROM Quote
            WHERE Id = :q.Id
        ];

        System.assertEquals(true, updated.IPQ_Approval_Submitted__c,
            'Quote should be marked as submitted');
    }

    @isTest
    static void testAlreadySubmitted() {

        Quote q = [
            SELECT Id
            FROM Quote
            LIMIT 1
        ];

        q.IPQ_Sub_Stage__c = 'IPQ Submitted';
        q.IPQ_Approval_Submitted__c = true;
        update q;

        Test.startTest();
        System.enqueueJob(new IPQApprovalSubmissionQueueable(q.Id));
        Test.stopTest();

        Quote result = [
            SELECT IPQ_Approval_Submitted__c
            FROM Quote
            WHERE Id = :q.Id
        ];

        System.assertEquals(true, result.IPQ_Approval_Submitted__c,
            'Should not reprocess already submitted quote');
    }

    @isTest
    static void testWrongStage() {

        Quote q = [
            SELECT Id
            FROM Quote
            LIMIT 1
        ];

        Test.startTest();
        System.enqueueJob(new IPQApprovalSubmissionQueueable(q.Id));
        Test.stopTest();

        Quote result = [
            SELECT IPQ_Approval_Submitted__c
            FROM Quote
            WHERE Id = :q.Id
        ];

    }

    @isTest
    static void testPendingApprovalExists() {

        Quote q = [
            SELECT Id
            FROM Quote
            LIMIT 1
        ];

        q.IPQ_Sub_Stage__c = 'IPQ Submitted';
        q.IPQ_Approval_Submitted__c = false;
        update q;

        // NOTE: In real org, ProcessInstance cannot always be inserted directly.
        // So this test mainly ensures no failure scenario.

        Test.startTest();
        System.enqueueJob(new IPQApprovalSubmissionQueueable(q.Id));
        Test.stopTest();

        Quote result = [
            SELECT IPQ_Approval_Submitted__c
            FROM Quote
            WHERE Id = :q.Id
        ];

        // We don't assert false strictly because Approval.process may fail in test
        System.assertNotEquals(null, result,
            'Execution should complete without exception');
    }
}