/**
 * @description Apex controller for Visualforce email templates.
 *              Provides the internal Salesforce org base URL so that
 *              links in email templates always redirect to the internal
 *              Salesforce login — not to any Experience Cloud / partner
 *              community portal login, regardless of which context
 *              (community, trigger, batch) triggers the email.
 */
public without sharing class LMSEmailTemplateController {

    public Id targetRecordId { get; set; }

    /**
     * Returns the base URL of this org (e.g. https://invixium--fullcopy.sandbox.my.salesforce.com).
     * Using URL.getOrgDomainURL() which is always the internal Salesforce URL and never the
     * Experience Cloud / community site URL.
     */
    public String getOrgBaseUrl() {
        String baseUrl = System.URL.getOrgDomainURL().toExternalForm();
        if (baseUrl.endsWith('/')) {
            baseUrl = baseUrl.substring(0, baseUrl.length() - 1);
        }
        return baseUrl;
    }

    /**
     * Returns the direct approval link if a pending work item exists,
     * otherwise falls back to the record view link.
     */
    public String getApprovalLink() {
        String baseUrl = getOrgBaseUrl();
        if (targetRecordId == null) {
            return baseUrl;
        }

        // Query if there's any pending approval workitem for this record
        List<ProcessInstanceWorkitem> workitems = [
            SELECT Id 
            FROM ProcessInstanceWorkitem 
            WHERE ProcessInstance.TargetObjectId = :targetRecordId 
              AND ProcessInstance.Status = 'Pending'
            LIMIT 1
        ];

        if (!workitems.isEmpty()) {
            return baseUrl + '/lightning/r/ProcessInstanceWorkitem/' + workitems[0].Id + '/view';
        }

        // Fallback to the standard record view page
        String sObjectType = targetRecordId.getSObjectType().getDescribe().getName();
        return baseUrl + '/lightning/r/' + sObjectType + '/' + targetRecordId + '/view';
    }
}