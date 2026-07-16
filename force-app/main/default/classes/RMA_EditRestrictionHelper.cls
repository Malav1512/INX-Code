public class RMA_EditRestrictionHelper {
    
    /**
     * Determines whether the current DML operation originated from a UI-based
     * (manual) user action, as opposed to an API/system-driven update.
     *
     * Returns TRUE  → block the edit (UI source)
     * Returns FALSE → allow the edit (API / system source)
     */
    public static Boolean isUIEdit() {
        
        // 1. Active REST API context → this is an inbound API call (e.g. ERP update)
        if (RestContext.request != null) {
            return false;
        }
        
        // 2. System async contexts → Batch, Future, Queueable, Scheduled jobs
        if (System.isBatch() || System.isFuture() || System.isQueueable() || System.isScheduled()) {
            return false;
        }
        
        // 3. Integration user making an API call via connected app (client credentials flow)
        //    They have the bypass Custom Permission BUT no active REST context here means
        //    they are in the UI — so we must still block them.
        //    Only allow if they are NOT in a UI session (i.e., called via external API tool).
        Boolean hasBypass = FeatureManagement.checkPermission('ERP_Integration_Bypass');
        
        if (hasBypass) {
            // No REST context + no async context + bypass permission = 
            // integration user logged into UI manually → block them
            return true;
        }
        
        // 4. All other cases are standard UI-based edits → block
        return true;
    }
    
    /**
     * Overloaded version that also allows updates when the integration user
     * is making a non-REST API call (e.g. via Apex DataLoader, Workbench, or 
     * a server-to-server tool that doesn't use REST endpoint).
     *
     * In that scenario, RestContext.request is null but the user carries the
     * bypass permission — so we trust the permission alone.
     *
     * Use this variant if your ERP integration does NOT use the REST API 
     * (e.g. uses SOAP API or Bulk API instead).
     */
    public static Boolean isUIEdit_SOAPOrBulkAPI() {
        
        // 1. System async contexts are always allowed
        if (System.isBatch() || System.isFuture() || System.isQueueable() || System.isScheduled()) {
            return false;
        }
        
        // 2. Trust the bypass Custom Permission alone (SOAP / Bulk API integration)
        //    WARNING: Only use this variant if the integration user CANNOT log into the UI.
        //    If they can log into the UI, this variant will NOT block their manual edits.
        if (FeatureManagement.checkPermission('ERP_Integration_Bypass')) {
            return false;
        }
        
        // 3. All other cases → UI edit → block
        return true;
    }
}