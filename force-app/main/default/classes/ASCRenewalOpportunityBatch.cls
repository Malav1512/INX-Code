/**
 * ASCRenewalOpportunityBatch
 * 
 * Scheduled batch class that automatically creates a Renewal Opportunity
 * under the partner Account whenever an ASC (License__c) is expiring within
 * the configurable window defined by Renewal_Opportunity_Window__c on the license.
 * 
 * Default window: 3 months (configurable per license record).
 * 
 * Automation: This batch is triggered daily by the "ASC Renewal Opportunity Scheduler"
 * Scheduled Flow (ASCRenewalOpportunityScheduler.flow-meta.xml) — no manual scheduling needed.
 */
public class ASCRenewalOpportunityBatch implements Database.Batchable<SObject>, Schedulable {

    // Fallback window in months if Renewal_Opportunity_Window__c is null on the license
    public static final Integer DEFAULT_WINDOW_MONTHS = 3;

    /**
     * When set in a test via ASCRenewalOpportunityBatch.testLicenseScope = new List<Id>{licId},
     * the batch only processes those specific license IDs.  This prevents the org-wide
     * dataset (accessed via @isTest(SeeAllData=true)) from triggering hundreds of
     * Opportunity→Flow→Quote chains in one DML and hitting governor limits.
     * Defaults to null — has NO effect in production.
     */
    @TestVisible
    private static List<Id> testLicenseScope = null;

    // ─── Schedulable ──────────────────────────────────────────────────────────

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new ASCRenewalOpportunityBatch(), 50);
    }

    // ─── Invocable (called by Scheduled Flow) ─────────────────────────────────

    /**
     * Invocable entry point — called by the "ASC Renewal Opportunity Scheduler" Scheduled Flow.
     * The Flow runs this automatically every day; no manual execution needed.
     */
    @InvocableMethod(
        label       = 'Run ASC Renewal Opportunity Batch'
        description = 'Executes the ASCRenewalOpportunityBatch to auto-create Renewal Opportunities for expiring ASC licenses.'
        category    = 'License'
    )
    public static void runBatch(List<String> unused) {
        // The List<String> parameter is required by the InvocableMethod contract;
        // the batch itself ignores it and queries all eligible licenses.
        Database.executeBatch(new ASCRenewalOpportunityBatch(), 50);
    }

    // ─── Batchable ────────────────────────────────────────────────────────────

    /**
     * Query all licenses that expire within the maximum possible window (24 months).
     * Individual filtering by each license's own window is done in execute().
     */
    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date maxFutureDate = Date.today().addMonths(24);

        // If a test has scoped the batch to specific licenses, restrict the query.
        // Has no effect in production (testLicenseScope is null by default).
        if (testLicenseScope != null && !testLicenseScope.isEmpty()) {
            return Database.getQueryLocator([
                SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                       Server__r.Account__c,
                       Server__r.Account__r.Name,
                       Server__r.Account__r.ParentId,
                       Server__r.Account__r.Parent.Name
                FROM License__c
                WHERE Id IN :testLicenseScope
                  AND DateExpires__c != null
                  AND DateExpires__c >= TODAY
                  AND DateExpires__c <= :maxFutureDate
            ]);
        }

        return Database.getQueryLocator([
            SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                   Server__r.Account__c,
                   Server__r.Account__r.Name,
                   Server__r.Account__r.ParentId,
                   Server__r.Account__r.Parent.Name
            FROM License__c
            WHERE DateExpires__c != null
              AND DateExpires__c >= TODAY
              AND DateExpires__c <= :maxFutureDate
        ]);
    }

    public void execute(Database.BatchableContext bc, List<License__c> scope) {

        // ── Step 1: Collect licenses that fall within their own configured window ──
        Date today = Date.today();
        List<License__c> eligibleLicenses = new List<License__c>();

        for (License__c lic : scope) {
            Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null)
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                : DEFAULT_WINDOW_MONTHS;

            Date windowCutoff = today.addMonths(windowMonths);
            Date expiryDate   = lic.DateExpires__c.date();

            if (expiryDate <= windowCutoff) {
                eligibleLicenses.add(lic);
            }
        }

        if (eligibleLicenses.isEmpty()) {
            return;
        }

        // ── Step 2: Find licenses that already have a Renewal Opportunity ──────
        Set<Id> licenseIds = new Set<Id>();
        for (License__c lic : eligibleLicenses) {
            licenseIds.add(lic.Id);
        }

        Set<Id> alreadyHasOpportunity = new Set<Id>();
        for (Opportunity opp : [
            SELECT Id, License__c
            FROM Opportunity
            WHERE License__c IN :licenseIds
              AND Type = 'Existing Business'
              AND StageName != 'Closed Lost'
        ]) {
            if (opp.License__c != null) {
                alreadyHasOpportunity.add(opp.License__c);
            }
        }

        // ── Step 3: Build Opportunities for eligible licenses without one ───────
        List<Opportunity> oppsToInsert = new List<Opportunity>();

        for (License__c lic : eligibleLicenses) {
            if (alreadyHasOpportunity.contains(lic.Id)) {
                continue; // Skip – Opportunity already exists for this license
            }

            // Determine the partner Account:
            // If the direct account has a parent, the parent is the partner
            Id partnerAccountId;
            String partnerAccountName;
            if (lic.Server__r != null && lic.Server__r.Account__r != null) {
                if (lic.Server__r.Account__r.ParentId != null) {
                    partnerAccountId   = lic.Server__r.Account__r.ParentId;
                    partnerAccountName = (lic.Server__r.Account__r.Parent != null)
                        ? lic.Server__r.Account__r.Parent.Name
                        : 'Partner';
                } else {
                    partnerAccountId   = lic.Server__r.Account__c;
                    partnerAccountName = lic.Server__r.Account__r.Name;
                }
            }

            if (partnerAccountId == null) {
                continue; // Cannot create opp without an account
            }

            Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null)
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                : DEFAULT_WINDOW_MONTHS;

            Date expiryDate   = lic.DateExpires__c.date();
            String expiryStr  = expiryDate.format();

            Opportunity opp = new Opportunity(
                Name                  = 'ASC Renewal - ' + lic.Name + ' - ' + expiryStr,
                AccountId             = partnerAccountId,
                Type                  = 'Existing Business',
                StageName             = 'Prospect',
                CloseDate             = expiryDate,
                Opportunity_tagging__c = 'Enterprise',
                Description           = 'Auto-generated renewal opportunity for ASC License ' + lic.Name
                                      + '. License expires on ' + expiryStr
                                      + '. Renewal window configured at ' + windowMonths + ' month(s).'
                                      + ' Partner: ' + partnerAccountName + '.',
                License__c            = lic.Id
            );

            oppsToInsert.add(opp);
        }

        // ── Step 4: Insert with partial success (don't fail the whole batch) ───
        if (!oppsToInsert.isEmpty()) {
            Database.insert(oppsToInsert, false);
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [SELECT Id, Status, NumberOfErrors, TotalJobItems, JobItemsProcessed 
                            FROM AsyncApexJob WHERE Id = :bc.getJobId()];
        System.debug('ASCRenewalOpportunityBatch finished. Status: ' + job.Status + 
                     ', Errors: ' + job.NumberOfErrors + 
                     ', Batches processed: ' + job.JobItemsProcessed + '/' + job.TotalJobItems);
    }
}