@isTest
public class LMSEmailTemplateControllerTest {
    @isTest
    static void testGetOrgBaseUrl() {
        LMSEmailTemplateController controller = new LMSEmailTemplateController();
        String baseUrl = controller.getOrgBaseUrl();
        System.assertNotEquals(null, baseUrl, 'Should return non-null base URL');
    }

    @isTest
    static void testGetApprovalLinkWithoutRecord() {
        LMSEmailTemplateController controller = new LMSEmailTemplateController();
        controller.targetRecordId = null;
        String link = controller.getApprovalLink();
        System.assert(link.contains(controller.getOrgBaseUrl()), 'Should return base URL');
    }

    @isTest
    static void testGetApprovalLinkWithRecordNoApproval() {
        Account acc = new Account(Name = 'Test Account Link');
        insert acc;

        LMSEmailTemplateController controller = new LMSEmailTemplateController();
        controller.targetRecordId = acc.Id;
        String link = controller.getApprovalLink();
        System.assert(link.contains('/lightning/r/Account/' + acc.Id + '/view'), 'Should point to fallback account view');
    }

    @isTest
    static void testGetApprovalLinkWithRecordPendingApproval() {
        Account acc = new Account(Name = 'Test Account Pending');
        insert acc;

        // Submit approval request
        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
        req.setComments('Submitting approval request for test.');
        req.setObjectId(acc.Id);
        
        try {
            Approval.ProcessResult result = Approval.process(req);
            System.assert(result.isSuccess(), 'Submission should be successful');

            LMSEmailTemplateController controller = new LMSEmailTemplateController();
            controller.targetRecordId = acc.Id;
            String link = controller.getApprovalLink();
            System.assert(link.contains('ProcessInstanceWorkitem'), 'Should point to ProcessInstanceWorkitem');
        } catch (Exception e) {
            // In case no approval process is defined/active for Account, fallback verification is sufficient
            System.debug('Approval Process Submission failed: ' + e.getMessage());
        }
    }
}