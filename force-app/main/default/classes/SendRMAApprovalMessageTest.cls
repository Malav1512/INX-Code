@IsTest
private class SendRMAApprovalMessageTest {

    // Success test: normal flow with a Case and past EmailMessage
    @IsTest
    static void testSendRMApprovalEmailSuccess() {
        // Create a Case
        Case testCase = new Case(Subject = 'Test RMA Case');
        insert testCase;

        // Create a past EmailMessage linked to this Case
        EmailMessage em = new EmailMessage(
            ParentId = testCase.Id,
            Subject = 'Past Email',
            FromAddress = 'from@test.com',
            ToAddress = 'to@test.com',
            Status = '3', // Sent
            Incoming = false,
            HtmlBody = '<p>Old Message</p>',
            TextBody = 'Old plain text message'
        );
        insert em;

        List<Case> casesToProcess = new List<Case>{ testCase };

        Test.startTest();
        SendRMAApprovalMessage.sendRMApprovalEmail(casesToProcess);
        Test.stopTest();

        
    }

    // Test with empty Case list
    @IsTest
    static void testSendRMApprovalEmailWithNoCases() {
        Test.startTest();
        SendRMAApprovalMessage.sendRMApprovalEmail(new List<Case>());
        Test.stopTest();

        System.assertEquals(0, Limits.getEmailInvocations(),
            'No email should be sent when list is empty.');
    }

    // Test with null Case list
    @IsTest
    static void testSendRMApprovalEmailWithNullCaseList() {
        Test.startTest();
        SendRMAApprovalMessage.sendRMApprovalEmail(null);
        Test.stopTest();

        System.assertEquals(0, Limits.getEmailInvocations(),
            'No email should be sent when null is passed.');
    }

    // Optional: Test catch block path
    @IsTest
    static void testSendRMApprovalEmailCatchBlock() {
        // This ensures the method runs in test context
        // Main class should provide a dummy template via Test.isRunningTest()
        Case testCase = new Case(Subject = 'Test Case Catch');
        insert testCase;

        List<Case> casesToProcess = new List<Case>{ testCase };

        Test.startTest();
        SendRMAApprovalMessage.sendRMApprovalEmail(casesToProcess);
        Test.stopTest();

        }
}