public class OpportunityCloseStatusHandler {

    public static void handleOpportunityUpdate(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {

        Set<Id> oppIdsToValidate = new Set<Id>();

        // Identify Opportunities being closed
        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);

            if (
                (opp.StageName == 'Order Received' ||
                 opp.StageName == 'Payment Received' ||
                 opp.StageName == 'Closed Lost' ||
                 opp.StageName == 'Closed Cancelled' ||
                 opp.StageName == 'Closed Unqalified')
                && opp.StageName != oldOpp.StageName
            ) {
                oppIdsToValidate.add(opp.Id);
            }
        }

        if (oppIdsToValidate.isEmpty()) return;

        // Query Quotes
        Map<Id, Boolean> oppHasNullQuoteStatus = new Map<Id, Boolean>();

        for (Quote q : [
            SELECT OpportunityId, Quote_Award_Status__c
            FROM Quote
            WHERE OpportunityId IN :oppIdsToValidate
        ]) {
            if (!oppHasNullQuoteStatus.containsKey(q.OpportunityId)) {
                oppHasNullQuoteStatus.put(q.OpportunityId, false);
            }

            if (q.Quote_Award_Status__c == null) {
                oppHasNullQuoteStatus.put(q.OpportunityId, true);
            }
        }

        // Final validation
        for (Opportunity opp : newList) {
            if (!oppIdsToValidate.contains(opp.Id)) continue;

            // 🔴 NEW CHECK: End Customer must not be null
            if (opp.End_Customer__c == null) {
                opp.addError('❗ End Customer is mandatory before closing the Opportunity.');
                continue; // stop further checks for this record
            }

            Boolean hasNullStatus =
                oppHasNullQuoteStatus.containsKey(opp.Id)
                ? oppHasNullQuoteStatus.get(opp.Id)
                : false;

            if (hasNullStatus) {
                opp.addError(
                    '❗ You cannot close this Opportunity. At least one related Quote is missing Quote Award Status.'
                );
            }
        }
    }
}