public with sharing class QuoteApprovalRedirectCtrl {

    public PageReference redirect() {

        Id quoteId = ApexPages.currentPage().getParameters().get('qid');
        System.debug('Quote ID fromapproval' + quoteId);

        // Find pending approval
        /*ProcessInstance pi = [
            SELECT Id
            FROM ProcessInstance
            WHERE TargetObjectId = :quoteId
            AND Status = 'Pending'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.debug('ProcessInsatce Id' + pi.Id);

		System.debug('User Id' +UserInfo.getUserId());

        // Find work item for current user
        ProcessInstanceWorkitem wi = [
            SELECT Id
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstanceId = :pi.Id
            LIMIT 1
        ];
        System.debug('ProcessInstanceWorkitem' + wi.Id);

        return new PageReference(
            '/lightning/r/ProcessInstanceWorkitem/' + wi.Id + '/view'
        );*/
        
        List<ProcessInstance> pis = [
            SELECT Id
            FROM ProcessInstance
            WHERE TargetObjectId = :quoteId
            AND Status = 'Pending'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];

        if (pis.isEmpty()) {
            return error('No pending approval found for this Quote.');
        }

        // Get all work items
        List<ProcessInstanceWorkitem> wis = [
            SELECT Id, ActorId
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstanceId = :pis[0].Id
        ];

        if (wis.isEmpty()) {
            return error('No approval work item found.');
        }

        Id currentUser = UserInfo.getUserId();

        //  Prefer work item assigned to current user
        for (ProcessInstanceWorkitem wi : wis) {
            if (wi.ActorId == currentUser) {
                return new PageReference(
                    '/lightning/r/ProcessInstanceWorkitem/' + wi.Id + '/view'
                );
            }
        }

        //  Fallback: redirect to first work item (Salesforce will enforce security)
        return new PageReference(
            '/lightning/r/ProcessInstanceWorkitem/' + wis[0].Id + '/view'
        );
    }

    private PageReference error(String msg) {
        ApexPages.addMessage(
            new ApexPages.Message(ApexPages.Severity.ERROR, msg)
        );
        return null;
    }
    
}