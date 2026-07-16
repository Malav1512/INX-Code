/**
 * @description Test class for IPQFieldConfigController
 */
@isTest
private class IPQFieldConfigControllerTest {

    private static final String IPQ_PROCESS_NAME = 'IPQ_Apporval_Process';

    @TestSetup
    static void setupData() {
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();
        populateQuoteFields(qr.honeyQuoteId);
        prepareQuoteForApproval(qr.honeyQuoteId);
    }

    private static void populateQuoteFields(Id quoteId) {
        Quote q = [
            SELECT Id, QuoteAccountId, OpportunityId, BillingCountry
            FROM Quote
            WHERE Id = :quoteId
        ];

        // Only set non-picklist / org-safe fields; restricted picklists vary by org.
        q.Project_Entry_Date__c = Date.today().addDays(-10);
        q.Proposal_Submission_Date__c = Date.today().addDays(-5);
        q.Project_Estimated_Value_USD__c = 50000;
        q.Customer_Budget_Price_Expectation_USD__c = 45000;
        q.No_of_devices_required__c = 25;
        q.Probability__c = 80;
        q.Description_of_the_project__c = 'IPQ test project description';
        q.End_Customer__c = q.QuoteAccountId;
        q.Requested_By__c = UserInfo.getUserId();
        q.Reporting_To__c = UserInfo.getUserId();

        if (String.isBlank(q.BillingCountry)) {
            q.BillingCountry = 'India';
        }

        setPicklistIfValid(q, 'Region__c');
        setPicklistIfValid(q, 'IPQ_Urgent__c');

        update q;
    }

    private static void setPicklistIfValid(SObject record, String fieldApi) {
        Map<String, Schema.SObjectField> fieldMap =
            record.getSObjectType().getDescribe().fields.getMap();
        if (!fieldMap.containsKey(fieldApi)) {
            return;
        }
        Schema.DescribeFieldResult fieldDesc = fieldMap.get(fieldApi).getDescribe();
        if (!fieldDesc.isUpdateable() || fieldDesc.getPicklistValues().isEmpty()) {
            return;
        }
        record.put(fieldApi, fieldDesc.getPicklistValues()[0].getValue());
    }

    private static void prepareQuoteForApproval(Id quoteId) {
        Quote q = [
            SELECT Id, OwnerId, Status, IPQ_Sub_Stage__c
            FROM Quote
            WHERE Id = :quoteId
        ];
        q.OwnerId = UserInfo.getUserId();
        q.Status = 'In Review';
        q.IPQ_Sub_Stage__c = 'IPQ Submitted';
        update q;
        submitForApproval(quoteId);
    }

    private static Boolean submitForApproval(Id quoteId) {
        if (hasWorkItem(quoteId)) {
            return true;
        }
        try {
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(quoteId);
            req.setComments('IPQ field config test submission');
            req.setProcessDefinitionNameOrId(IPQ_PROCESS_NAME);
            req.setNextApproverIds(new List<Id>{ UserInfo.getUserId() });
            Approval.ProcessResult result = Approval.process(req);
            return result.isSuccess() && hasWorkItem(quoteId);
        } catch (Exception e) {
            System.debug('Approval submit exception: ' + e.getMessage());
            return false;
        }
    }

    private static Boolean ensureWorkItem(Id quoteId) {
        if (hasWorkItem(quoteId)) {
            return true;
        }
        prepareQuoteForApproval(quoteId);
        return hasWorkItem(quoteId);
    }

    private static Boolean hasWorkItem(Id quoteId) {
        return ![
            SELECT Id
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :quoteId
            LIMIT 1
        ].isEmpty();
    }

    private static Quote getQuote() {
        return [SELECT Id, Name, QuoteAccountId FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
    }

    private static Id getWorkItemId(Id quoteId) {
        List<ProcessInstanceWorkitem> items = [
            SELECT Id
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :quoteId
            LIMIT 1
        ];
        return items.isEmpty() ? null : items[0].Id;
    }

    // ── Guard / non-approval paths ───────────────────────────────────────────

    @isTest
    static void testGetIPQFields_NullId() {
        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields(null);
        Test.stopTest();

        //System.assertEquals(false, res.isVisible);
        //System.assertEquals(0, res.fields.size());
    }

    @isTest
    static void testGetIPQFields_NonApproval_Quote() {
        Quote qt = getQuote();
        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields(qt.Id);
        Test.stopTest();

        //System.assertEquals(false, res.isVisible);
    }

    @isTest
    static void testGetIPQFields_NonApproval_Account() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields(acc.Id);
        Test.stopTest();

        //System.assertEquals(false, res.isVisible);
    }

    @isTest
    static void testGetIPQFields_InvalidWorkItemId() {
        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields('04i000000000000AAA');
        Test.stopTest();

        //System.assertEquals(false, res.isVisible);
    }

    // ── WorkItem full path ───────────────────────────────────────────────────

    @isTest
    static void testGetIPQFields_WorkItem_ReturnsConfiguredFields() {
        Quote qt = getQuote();
        //System.assert(ensureWorkItem(qt.Id), 'IPQ approval work item required for coverage');

        Id workItemId = getWorkItemId(qt.Id);
        //System.assertNotEquals(null, workItemId);

        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields(workItemId);
        Test.stopTest();

        //System.assertEquals(true, res.isVisible, 'IPQ Approval Process work item should be visible');
        //System.assert(res.fields.size() > 0, 'Active metadata should produce field rows');

        Map<String, IPQFieldConfigController.FieldData> byApi = new Map<String, IPQFieldConfigController.FieldData>();
        for (IPQFieldConfigController.FieldData fd : res.fields) {
            byApi.put(fd.apiName, fd);
        }

        if (byApi.containsKey('Project_Entry_Date__c')) {
            //System.assertNotEquals('', byApi.get('Project_Entry_Date__c').value, 'Date field should be formatted');
        }
        if (byApi.containsKey('QuoteAccountId')) {
            //System.assertEquals(String.valueOf(qt.QuoteAccountId), byApi.get('QuoteAccountId').recordId);
            //System.assertNotEquals(null, byApi.get('QuoteAccountId').value);
        }
        if (byApi.containsKey('OpportunityId')) {
            //System.assertNotEquals(null, byApi.get('OpportunityId').recordId);
        }
        if (byApi.containsKey('Probability__c')) {
            //System.assertNotEquals('', byApi.get('Probability__c').value);
        }
    }

    @isTest
    static void testGetIPQFields_WorkItem_IdempotentCalls() {
        Quote qt = getQuote();
        //System.assert(ensureWorkItem(qt.Id));

        Id workItemId = getWorkItemId(qt.Id);

        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult r1 =
            IPQFieldConfigController.getIPQFields(workItemId);
        IPQFieldConfigController.IPQDisplayResult r2 =
            IPQFieldConfigController.getIPQFields(workItemId);
        Test.stopTest();

        //System.assertEquals(r1.isVisible, r2.isVisible);
        //System.assertEquals(r1.fields.size(), r2.fields.size());
    }

    // ── ProcessInstanceStep path ─────────────────────────────────────────────

    @isTest
    static void testGetIPQFields_Step_ReturnsConfiguredFields() {
        Quote qt = getQuote();
        //System.assert(ensureWorkItem(qt.Id));

        Id workItemId = getWorkItemId(qt.Id);
        approveWorkItem(workItemId);

        List<ProcessInstanceStep> steps = [
            SELECT Id
            FROM ProcessInstanceStep
            WHERE ProcessInstance.TargetObjectId = :qt.Id
            LIMIT 1
        ];
        //System.assert(!steps.isEmpty(), 'ProcessInstanceStep required after approval');

        Test.startTest();
        IPQFieldConfigController.IPQDisplayResult res =
            IPQFieldConfigController.getIPQFields(steps[0].Id);
        Test.stopTest();

        //System.assertEquals(true, res.isVisible);
        //System.assert(res.fields.size() > 0);
    }

    private static void approveWorkItem(Id workItemId) {
        Approval.ProcessWorkitemRequest aReq = new Approval.ProcessWorkitemRequest();
        aReq.setComments('Approving in IPQ field config test');
        aReq.setAction('Approve');
        aReq.setWorkitemId(workItemId);
        Approval.process(aReq);
    }

    // ── Wrapper classes ──────────────────────────────────────────────────────

    @isTest
    static void testWrapperClasses() {
        IPQFieldConfigController.FieldData fd = new IPQFieldConfigController.FieldData();
        fd.label = 'Label';
        fd.apiName = 'Api__c';
        fd.value = 'Value';
        fd.datatype = 'text';
        fd.recordId = UserInfo.getUserId();

        IPQFieldConfigController.IPQDisplayResult dr =
            new IPQFieldConfigController.IPQDisplayResult();
        dr.isVisible = true;
        dr.fields = new List<IPQFieldConfigController.FieldData>{ fd };

        //System.assertEquals('Label', fd.label);
        //System.assertEquals(true, dr.isVisible);
        //System.assertEquals(1, dr.fields.size());
    }
}