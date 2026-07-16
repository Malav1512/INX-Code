public with sharing class CreateQuoteHelper {

    @InvocableMethod
    public static List<QuoteResult> createQuote(List<QuoteInput> inputList) {
        List<QuoteResult> results = new List<QuoteResult>();

        for (QuoteInput input : inputList) {
            
            // 1. Create the Quote
            Quote q = new Quote(
                OpportunityId = input.opportunityId,
                Name = input.quoteName,
                QuoteAccountId = input.quoteAccountId,
                End_Customer__c = input.endCustomer,
                Status = 'Initial',
                Created_In_Initial__c = true
            );
            insert q;

            // 2. Enqueue sync operation (runs in NEW transaction)
            // False because we don't need refresh for the initial create/sync flow
            System.enqueueJob(new SyncQuoteJob(input.opportunityId, q.Id,false));

            // 3. Return quoteId
            QuoteResult r = new QuoteResult();
            r.quoteId = q.Id;
            results.add(r);
        }

        return results;
    }

    // -----------------------------
    // Queueable Class for Syncing
    // -----------------------------
    public class SyncQuoteJob implements Queueable {
        Id oppId;
        Id quoteId;
        Boolean shouldRefreshQuote;

        public SyncQuoteJob(Id oppId, Id quoteId,Boolean shouldRefreshQuote) {
            this.oppId = oppId;
            this.quoteId = quoteId;
            this.shouldRefreshQuote = shouldRefreshQuote;
        }

        public void execute(QueueableContext qc) {
            // Log for debugging
            System.debug('>>> SyncQuoteJob executing for Opportunity: ' + oppId + ', Quote: ' + quoteId + ', shouldRefreshQuote: ' + shouldRefreshQuote);
            
            // Sync Opportunity SyncedQuoteId
            try {
                Opportunity opp = new Opportunity(
                    Id = oppId,
                    SyncedQuoteId = quoteId
                );
                update opp;
                System.debug('>>> Opportunity synced successfully.');

                // Trigger UI refresh if requested
                if (shouldRefreshQuote == true) {
                    Quote_Refresh_Event__e evt = new Quote_Refresh_Event__e(
                        QuoteId__c = String.valueOf(quoteId),
                        Action__c  = 'SYNC_COMPLETE'
                    );

                    EventBus.publish(new List<SObject>{ evt });
                    System.debug('>>> Quote_Refresh_Event__e published');
                }
            } catch (Exception e) {
                System.debug('>>> Error in SyncQuoteJob: ' + e.getMessage());
            }
        }
    }

    // -----------------------------
    // Input Wrapper
    // -----------------------------
    public class QuoteInput {
        @InvocableVariable public String opportunityId;
        @InvocableVariable public String quoteName;
        @InvocableVariable public String quoteAccountId;
        @InvocableVariable public String endCustomer;
    }

    // -----------------------------
    // Output Wrapper
    // -----------------------------
    public class QuoteResult {
        @InvocableVariable public String quoteId;
    }
    
}