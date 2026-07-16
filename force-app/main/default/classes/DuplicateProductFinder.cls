public class DuplicateProductFinder {

    public class OpportunityResult {
        public Id opportunityId;
        public String opportunityName;
        public List<String> duplicateProductNames;

        public OpportunityResult(Id oppId, String oppName, List<String> productNames) {
            this.opportunityId = oppId;
            this.opportunityName = oppName;
            this.duplicateProductNames = productNames;
        }
    }

    public static void findDuplicates() {

        // Map: OppId → (ProductId → count)
        Map<Id, Map<Id, Integer>> oppProductCountMap = new Map<Id, Map<Id, Integer>>();
        Map<Id, String> oppNames = new Map<Id, String>();
        Map<Id, Map<Id, String>> oppProductNameMap = new Map<Id, Map<Id, String>>();

        List<OpportunityLineItem> lineItems = [
            SELECT Id, OpportunityId, Product2Id, Product2.Name, Opportunity.Name
            FROM OpportunityLineItem
            WHERE OpportunityId != null
            ORDER BY OpportunityId
        ];

        for (OpportunityLineItem oli : lineItems) {
            Id oppId   = oli.OpportunityId;
            Id prodId  = oli.Product2Id;
            String prodName = oli.Product2 != null ? oli.Product2.Name : 'Unknown Product';

            oppNames.put(oppId, oli.Opportunity.Name);

            if (!oppProductCountMap.containsKey(oppId)) {
                oppProductCountMap.put(oppId, new Map<Id, Integer>());
                oppProductNameMap.put(oppId, new Map<Id, String>());
            }

            Map<Id, Integer> productCount = oppProductCountMap.get(oppId);
            productCount.put(prodId, productCount.containsKey(prodId) ? productCount.get(prodId) + 1 : 1);
            oppProductNameMap.get(oppId).put(prodId, prodName);
        }

        List<OpportunityResult> results = new List<OpportunityResult>();

        for (Id oppId : oppProductCountMap.keySet()) {
            List<String> duplicates = new List<String>();

            for (Id prodId : oppProductCountMap.get(oppId).keySet()) {
                Integer cnt = oppProductCountMap.get(oppId).get(prodId);
                if (cnt > 1) {
                    String pName = oppProductNameMap.get(oppId).get(prodId);
                    duplicates.add(pName + ' (x' + cnt + ')');
                }
            }

            if (!duplicates.isEmpty()) {
                results.add(new OpportunityResult(oppId, oppNames.get(oppId), duplicates));
            }
        }
		 System.debug('⚠️ Opportunities with Duplicate Products: ' + results.size());
        System.debug('----------------------------------------------------');
        for (DuplicateProductFinder.OpportunityResult r : results) {
            System.debug('Opportunity: ' + r.opportunityName + ' | ID: ' + r.opportunityId);
            System.debug('   Duplicate Products: ' + String.join(r.duplicateProductNames, ', '));
            System.debug('----------------------------------------------------');
        }
       // return results;
    }
}