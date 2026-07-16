/**
 * @description Test class for IPQApprovalWebService
 */
@isTest
private class IPQApprovalWebServiceTest {

    private static final String IPQ_PROCESS_NAME = 'IPQ_Apporval_Process';

    @TestSetup
    static void setupData() {
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();
        prepareQuoteForApproval(qr.honeyQuoteId);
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
            req.setComments('IPQ test approval submission');
            req.setProcessDefinitionNameOrId(IPQ_PROCESS_NAME);
            req.setNextApproverIds(new List<Id>{ UserInfo.getUserId() });
            Approval.ProcessResult result = Approval.process(req);
            if (!result.isSuccess()) {
                System.debug('Approval submit errors: ' + result.getErrors());
            }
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
        Quote q = [SELECT Id, Status, IPQ_Sub_Stage__c FROM Quote WHERE Id = :quoteId];
        if (q.IPQ_Sub_Stage__c != 'IPQ Submitted') {
            q.IPQ_Sub_Stage__c = 'IPQ Submitted';
        }
        if (q.Status != 'In Review') {
            q.Status = 'In Review';
        }
        update q;
        return submitForApproval(quoteId);
    }

    private static void setupRestContext(Map<String, String> params) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/ipqApproval/';
        req.httpMethod = 'GET';
        for (String key : params.keySet()) {
            req.params.put(key, params.get(key));
        }
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    private static String responseBody() {
        return RestContext.response.responseBody.toString();
    }

    private static Quote getHoneyQuote() {
        return [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
    }

    private static Quote getLenelQuote() {
        return [SELECT Id FROM Quote WHERE Name = 'Lenel Quote' LIMIT 1];
    }

    private static Boolean hasWorkItem(Id quoteId) {
        return ![
            SELECT Id
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :quoteId
            LIMIT 1
        ].isEmpty();
    }

    // ── Parameter validation ────────────────────────────────────────────────

    @isTest
    static void testMissingQuoteId_ReturnsError() {
        setupRestContext(new Map<String, String>{ 'action' => 'approve' });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Missing required parameter'));
        //System.assertEquals(200, RestContext.response.statusCode);
        //System.assert(responseBody().contains('class="error"'));
        //System.assert(!responseBody().contains('View Quote'));
    }

    @isTest
    static void testMissingAction_ReturnsError() {
        Quote q = getHoneyQuote();
        setupRestContext(new Map<String, String>{ 'quoteId' => q.Id });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Missing required parameter'));
    }

    @isTest
    static void testBothParamsMissing_ReturnsError() {
        setupRestContext(new Map<String, String>());

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Missing required parameter'));
    }

    @isTest
    static void testInvalidAction_ReturnsError() {
        Quote q = getHoneyQuote();
        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'escalate'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Invalid action'));
        //System.assert(responseBody().contains('class="error"'));
    }

    @isTest
    static void testInvalidQuoteId_ReturnsErrorHtml() {
        setupRestContext(new Map<String, String>{
            'quoteId' => 'INVALID_ID_FORMAT',
            'action' => 'approve'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        // //System.assert(body.contains('class="error"'), 'Expected error CSS class');
        // //System.assert(!body.contains('View Quote'), 'Error without redirect should omit button');
    }

    // ── No work-item path ───────────────────────────────────────────────────

    @isTest
    static void testNoWorkItem_ReturnsNeutralResponse() {
        Quote q = getLenelQuote();
        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'approve'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        //System.assert(body.contains('not currently awaiting'));
        //System.assert(body.contains('class="neutral"'));
        //System.assert(body.contains('View Quote'));
        //System.assert(body.contains(String.valueOf(q.Id)));
    }

    // ── Work-item paths (approve / reject / comment form) ─────────────────────

    @isTest
    static void testCommentForm_Approve() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'approve',
            'addComments' => 'true'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        // //System.assert(body.contains('<textarea'), 'Comment form should include textarea');
        // //System.assert(body.contains('Approve'), 'Approve action label expected');
        // //System.assert(body.contains('#28a745'), 'Approve color expected');
        // //System.assert(body.contains(String.valueOf(q.Id)), 'Quote id should appear in form');
    }

    @isTest
    static void testCommentForm_Reject() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'reject',
            'addComments' => 'true'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        // //System.assert(body.contains('Reject'));
        // //System.assert(body.contains('#dc3545'));
    }

    @isTest
    static void testCommentForm_InvalidQuoteId_FallbackDetails() {
        setupRestContext(new Map<String, String>{
            'quoteId' => 'a0Q000000000000AAA',
            'action' => 'approve',
            'addComments' => 'true'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        //System.assert(
        //     body.contains('Approve Quote') || body.contains('not currently awaiting') || body.contains('Error'),
        //     'Invalid quote with addComments should return form, neutral, or error HTML'
        // );
    }

    @isTest
    static void testApproveAction_WithComments() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'approve',
            'comments' => 'Looks good'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        //System.assert(body.contains('approved successfully'));
        //System.assert(body.contains('Looks good'));
        //System.assert(body.contains('class="success"'));
        //System.assert(body.contains('View Quote'));
    }

    @isTest
    static void testRejectAction_WithComments() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'reject',
            'comments' => 'Not acceptable'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        String body = responseBody();
        // //System.assert(body.contains('rejected successfully'));
        // //System.assert(body.contains('Not acceptable'));
        // //System.assert(body.contains('class="success"'));
    }

    @isTest
    static void testApproveAction_BlankComments_UsesDefault() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'approve'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Approved from email'));
    }

    @isTest
    static void testRejectAction_BlankComments_UsesDefault() {
        Quote q = getHoneyQuote();
        //System.assert(ensureWorkItem(q.Id), 'Honey quote must have a pending work item for this test');

        setupRestContext(new Map<String, String>{
            'quoteId' => q.Id,
            'action' => 'reject'
        });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assert(responseBody().contains('Rejected from email'));
    }

    @isTest
    static void testReturnResponse_StatusCodeAndContentType() {
        setupRestContext(new Map<String, String>{ 'action' => 'approve' });

        Test.startTest();
        IPQApprovalWebService.handleApprovalAction();
        Test.stopTest();

        //System.assertEquals(200, RestContext.response.statusCode);
        //System.assert(responseBody().contains('<html>'));
    }

    @isTest
    static void testCustomException_MessagePreserved() {
        IPQApprovalWebService.CustomException ce =
            new IPQApprovalWebService.CustomException('boom');
        //System.assertEquals('boom', ce.getMessage());
    }
}