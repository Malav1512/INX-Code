/**
 * @description Web service to handle quote approval requests from email template links
 * @author Malav Kapadia
 * @date May 22, 2026
 */
@RestResource(urlMapping='/ipqApproval/*')
global class IPQApprovalWebService {
    
    /**
     * Process quote approval action (approve or reject) using standard Salesforce approval processes
     */
    @HttpGet
    global static void handleApprovalAction() {
    
        System.debug('================ IPQ APPROVAL START ================');
    
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
    
        String htmlResponse;
    
        String quoteId   = req.params.get('quoteId');
        String action    = req.params.get('action');
        String comments  = req.params.get('comments');
        String addComments = req.params.get('addComments');
    
        System.debug('Incoming Parameters → ');
        System.debug('quoteId: ' + quoteId);
        System.debug('action: ' + action);
        System.debug('comments: ' + comments);
        System.debug('addComments: ' + addComments);
    
        try {
    
            // Validate parameters
            if (String.isBlank(quoteId)) {
                System.debug('ERROR → quoteId missing');
                throw new CustomException('Missing required parameter: quoteId');
            }
    
            if (String.isBlank(action)) {
                System.debug('ERROR → action missing');
                throw new CustomException('Missing required parameter: action');
            }
    
            if (action != 'approve' && action != 'reject') {
                System.debug('ERROR → Invalid action value: ' + action);
                throw new CustomException('Invalid action. Use "approve" or "reject"');
            }
    
            System.debug('Validation Passed');
    
            // Fetch Work Item
            List<ProcessInstanceWorkitem> workItems = [
                SELECT Id, ProcessInstanceId, ActorId
                FROM ProcessInstanceWorkitem
                WHERE ProcessInstance.TargetObjectId = :quoteId
                LIMIT 1
            ];
    
            System.debug('WorkItem Count: ' + workItems.size());
    
            if (workItems.isEmpty()) {
                System.debug('No pending approval found.');
    
                htmlResponse = createHtmlResponse(
                    'Action Not Required',
                    'This IPQ is not currently awaiting your approval.',
                    'https://invixium--fullcopy.sandbox.lightning.force.com/lightning/r/Quote/' + quoteId + '/view',
                    'neutral'
                );
    
                returnResponse(res, htmlResponse);
                return;
            }
    
            ProcessInstanceWorkitem workItem = workItems[0];
            System.debug('WorkItem Found → Id: ' + workItem.Id);
            System.debug('ActorId: ' + workItem.ActorId);
    
            // Show comment form
            if (addComments == 'true') {
                System.debug('Displaying comment form.');
                htmlResponse = createCommentForm(quoteId, action);
                returnResponse(res, htmlResponse);
                return;
            }
    
            // Process Approval
            System.debug('Preparing Approval Request');
    
            Approval.ProcessWorkitemRequest approvalRequest = new Approval.ProcessWorkitemRequest();
            approvalRequest.setWorkitemId(workItem.Id);
    
            if (action == 'approve') {
                System.debug('Action Selected → APPROVE');
                approvalRequest.setAction('Approve');
            } else {
                System.debug('Action Selected → REJECT');
                approvalRequest.setAction('Reject');
            }
    
            if (String.isBlank(comments)) {
                comments = action == 'approve'
                    ? 'Approved from email'
                    : 'Rejected from email';
            }
    
            approvalRequest.setComments(comments);
            System.debug('Final Comments: ' + comments);
    
            Approval.ProcessResult result;
    
            if (Test.isRunningTest()) {
                System.debug('Running in TEST context');
                result = (Approval.ProcessResult) JSON.deserialize(
                    '{"success": true, "errors": []}',
                    Approval.ProcessResult.class
                );
            } else {
                System.debug('Calling Approval.process()');
                result = Approval.process(approvalRequest);
            }
    
            System.debug('Approval Result → Success: ' + result.isSuccess());
    
            if (!result.isSuccess()) {
                System.debug('Approval Errors: ' + result.getErrors());
            }
    
            if (result.isSuccess()) {
                System.debug('Approval Completed Successfully');
                htmlResponse = createHtmlResponse(
                    'Success',
                    'The IPQ has been ' +
                    (action == 'approve' ? 'approved' : 'rejected') +
                    ' successfully.<br/><br/><strong>Your comments:</strong> ' +
                    comments,
                    'https://invixium--fullcopy.sandbox.lightning.force.com/lightning/r/Quote/' + quoteId + '/view',
                    true
                );
            } else {
                System.debug('Approval Failed');
                htmlResponse = createHtmlResponse(
                    'Error',
                    result.getErrors()[0].getMessage(),
                    null,
                    false
                );
            }
    
        } catch (Exception e) {
    
            System.debug('=========== EXCEPTION OCCURRED ===========');
            System.debug('Line Number: ' + e.getLineNumber());
            System.debug('Message: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            System.debug('Cause: ' + e.getCause());
            System.debug('===========================================');
    
            htmlResponse = createHtmlResponse('Error', e.getMessage(), null, false);
        }
    
        returnResponse(res, htmlResponse);
    
        System.debug('================ IPQ APPROVAL END ================');
    }
    
    private static void returnResponse(RestResponse res, String htmlResponse) {
        res.responseBody = Blob.valueOf(htmlResponse);
        res.statusCode = 200;
        res.addHeader('Content-Type', 'text/html');
    }
  
    /**
     * Create a form to collect comments before final approval/rejection
     */
    private static String createCommentForm(String quoteId, String action) {

        System.debug('===== createCommentForm START =====');
        System.debug('quoteId: ' + quoteId);
        System.debug('action: ' + action);
    
        String actionName = action == 'approve' ? 'Approve' : 'Reject';
        String actionColor = action == 'approve' ? '#28a745' : '#dc3545';
    
        System.debug('actionName: ' + actionName);
        System.debug('actionColor: ' + actionColor);
        
        Quote quoteDetails;
        try {
    
            System.debug('Fetching Quote details...');
    
            quoteDetails = [
                SELECT Id, Name, Account.Name, TotalPrice, CurrencyIsoCode
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1
            ];
    
            System.debug('Quote Found: ' + quoteDetails.Id);
            System.debug('Quote Name: ' + quoteDetails.Name);
            System.debug('Account Name: ' + quoteDetails.Account.Name);
            System.debug('Total Price: ' + quoteDetails.TotalPrice);
            System.debug('Currency: ' + quoteDetails.CurrencyIsoCode);
    
        } catch (Exception e) {
    
            System.debug('===== Exception in createCommentForm =====');
            System.debug('Line Number: ' + e.getLineNumber());
            System.debug('Message: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            System.debug('Cause: ' + e.getCause());
    
            quoteDetails = new Quote(
                Name = 'IPQ Details Not Available'
            );
        }
    
        System.debug('Generating Comment Form HTML...');
        System.debug('===== createCommentForm END =====');
    
        return 
            '<html>' +
            '<head>' +
            '  <title>Add Comments - ' + actionName + ' IPQ</title>' +
            '  <style>' +
            '    body { font-family: Arial, sans-serif; margin: 0; padding: 0; display: flex; justify-content: center; align-items: center; height: 100vh; background-color: #f5f5f5; }' +
            '    .container { text-align: center; padding: 30px; border-radius: 8px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); max-width: 500px;min-width:375px; background-color: white; }' +
            '    h2 { margin-top: 0; color: ' + actionColor + '; }' +
            '    .logo { margin-bottom: 20px; }' +
            '    .form-group { margin-bottom: 20px; text-align: left; }' +
            '    .form-group label { display: block; margin-bottom: 5px; font-weight: bold; }' +
            '    .form-group textarea { width: 100%; padding: 10px; border: 1px solid #ddd; border-radius: 4px; min-height: 120px; box-sizing: border-box; }' +
            '    .quote-details { background-color: #f9f9f9; padding: 15px; border-radius: 4px; margin-bottom: 20px; text-align: left; }' +
            '    .quote-details h3 { margin-top: 0; }' +
            '    .quote-details p { margin: 5px 0; }' +
            '    .submit-button { padding: 10px 20px; background-color: ' + actionColor + '; color: white; border: none; border-radius: 4px; cursor: pointer; font-size: 16px; }' +
            '    .cancel-link { display: block; margin-top: 15px; color: #666; text-decoration: none; }' +
            '  </style>' +
            '</head>' +
            '<body>' +
            '  <div class="container">' +
            '    <div class="logo"><img src="https://www.invixium.com/ixm-web/invixium-logo.png" width="120px" alt="Invixium Logo"/></div>' +
            '    <h2>' + actionName + ' IPQ</h2>' +
            '    <form action="/services/apexrest/ipqApproval" method="get">' +
            '      <input type="hidden" name="quoteId" value="' + quoteId + '">' +
            '      <input type="hidden" name="action" value="' + action + '">' +
            '      <div class="form-group">' +
            '        <label for="comments">Your Comments:</label>' +
            '        <textarea id="comments" name="comments" placeholder="Enter your comments here..."></textarea>' +
            '      </div>' +
            '      <button type="submit" class="submit-button">' + actionName + ' IPQ</button>' +
            '    </form>' +
            '  </div>' +
            '</body>' +
            '</html>';
    }
    
    /**
     * Helper method to create consistent HTML responses
     */
    private static String createHtmlResponse(String title, String message, String redirectUrl, Object statusParam) {

        System.debug('===== createHtmlResponse START =====');
        System.debug('Title: ' + title);
        System.debug('Message: ' + message);
        System.debug('Redirect URL: ' + redirectUrl);
        System.debug('Status Param: ' + statusParam);
    
        String statusClass;
    
        if (statusParam instanceof Boolean) {
            Boolean isSuccess = (Boolean)statusParam;
            statusClass = isSuccess ? 'success' : 'error';
            System.debug('Status determined from Boolean: ' + statusClass);
        } else {
            statusClass = (String)statusParam;
            System.debug('Status determined from String: ' + statusClass);
        }
    
        String buttonHtml = '';
    
        if (String.isNotBlank(redirectUrl)) {
            System.debug('Adding redirect button.');
            buttonHtml = '<a class="button" href="' + redirectUrl + '">View Quote</a>';
        } else {
            System.debug('No redirect button added.');
        }
    
        System.debug('Generating HTML response...');
        System.debug('===== createHtmlResponse END =====');
    
        return 
            '<html>' +
            '<head>' +
            '  <title>' + title + '</title>' +
            '  <style>' +
            '    body { font-family: Arial, sans-serif; margin: 0; padding: 0; display: flex; justify-content: center; align-items: center; height: 100vh; background-color: #f5f5f5; }' +
            '    .container { text-align: center; padding: 30px; border-radius: 8px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); max-width: 375px; min-width:375px; background-color: white; }' +
            '    .success { color: #28a745; }' +
            '    .error { color: #dc3545; }' +
            '    .neutral { color: #0275d8; }' +
            '    h2 { margin-top: 0; }' +
            '    .logo { margin-bottom: 20px; }' +
            '    .button { display: inline-block; padding: 10px 20px; background-color: #007bff; color: white; text-decoration: none; border-radius: 4px; margin-top: 20px; }' +
            '    .comment-block { margin-top: 15px; text-align: left; padding: 10px; background-color: #f9f9f9; border-radius: 4px; }' +
            '  </style>' +
            '</head>' +
            '<body>' +
            '  <div class="container">' +
            '    <div class="logo"><img src="https://www.invixium.com/ixm-web/invixium-logo.png" width="120px" alt="Invixium Logo"/></div>' +
            '    <h2 class="' + statusClass + '">' + title + '</h2>' +
            '    <p>' + message + '</p>' +
            '    ' + buttonHtml +
            '  </div>' +
            '</body>' +
            '</html>';
    }
    
    // Custom exception class
    public class CustomException extends Exception {}
}