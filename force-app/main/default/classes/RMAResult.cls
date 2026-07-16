/**
 * RMAResult
 * ─────────────────────────────────────────────────────────────────────────────
 * Response object returned from RMAIntegrationService back to the LWC.
 * ─────────────────────────────────────────────────────────────────────────────
 */
public with sharing class RMAResult {
 
    @AuraEnabled public Boolean success      { get; set; }
    @AuraEnabled public String  rmaId        { get; set; }   // ERP-generated RMID
    @AuraEnabled public String  recordId     { get; set; }   // Salesforce record Id
    @AuraEnabled public String  errorMessage { get; set; }
 
    // ── Factory methods ──────────────────────────────────────────────────────
 
    public static RMAResult success(String rmaId, Id recordId) {
        RMAResult r   = new RMAResult();
        r.success     = true;
        r.rmaId       = rmaId;
        r.recordId    = String.valueOf(recordId);
        return r;
    }
 
    public static RMAResult failure(String errorMessage) {
        RMAResult r   = new RMAResult();
        r.success     = false;
        r.errorMessage = errorMessage;
        return r;
    }
}