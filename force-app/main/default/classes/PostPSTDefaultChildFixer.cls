public class PostPSTDefaultChildFixer implements Queueable {

    private Id quoteId;

    // Changed to List-based storage to handle duplicate fingerprints
    private Map<String, List<Map<String, Object>>> oldDefaultChildFingerprintData;

    public PostPSTDefaultChildFixer(
        Id quoteId,
        Map<String, List<Map<String, Object>>> oldDefaultChildFingerprintData
    ) {
        this.quoteId = quoteId;
        this.oldDefaultChildFingerprintData = oldDefaultChildFingerprintData;

    }

    public void execute(QueueableContext context) {

        // Safety guard: if nothing captured from OLD quote, do not delete anything
        if (oldDefaultChildFingerprintData == null ||
            oldDefaultChildFingerprintData.isEmpty()) {

            System.debug('No old default child fingerprints found. Skipping cleanup.');
            if (!Test.isRunningTest()) {
            System.enqueueJob(new CalloutPricingProcedure(quoteId));
            }
            return;
        }

        System.debug('Old default child fingerprints available: ' +
            oldDefaultChildFingerprintData.keySet());

        // 1. Load all Quote Line Items
        Map<Id, QuoteLineItem> qliMap = new Map<Id, QuoteLineItem>(
            [SELECT Id,
                    Product2Id,
                    Quantity,
                    Discount,
                    SubscriptionTerm,
                    PricebookEntry.ProductSellingModel.SellingModelType,EndDate,
                    Product_Name__c,Product_Description__c // Change For Product Name and Description
             FROM QuoteLineItem
             WHERE QuoteId = :quoteId]
        );

        // 2. Load Quote Line Relationships (RLM)
        Map<Id, Id> childToParentQLI = new Map<Id, Id>();
        Set<Id> parentProducts = new Set<Id>();
        Set<Id> childProducts = new Set<Id>();

        for (QuoteLineRelationship rel : [
            SELECT MainQuoteLineId, AssociatedQuoteLineId
            FROM QuoteLineRelationship
            WHERE MainQuoteLineId IN :qliMap.keySet()
        ]) {
            childToParentQLI.put(rel.AssociatedQuoteLineId, rel.MainQuoteLineId);

            QuoteLineItem parent = qliMap.get(rel.MainQuoteLineId);
            QuoteLineItem child = qliMap.get(rel.AssociatedQuoteLineId);

            if (parent != null && child != null) {
                parentProducts.add(parent.Product2Id);
                childProducts.add(child.Product2Id);
            }
        }

        // 3. Identify default children using ProductRelatedComponent
        Set<String> defaultSignatures = new Set<String>();

        if (!parentProducts.isEmpty() && !childProducts.isEmpty()) {
            for (ProductRelatedComponent prc : [
                SELECT ParentProductId, ChildProductId
                FROM ProductRelatedComponent
                WHERE IsDefaultComponent = true
                  AND ParentProductId IN :parentProducts
                  AND ChildProductId IN :childProducts
            ]) {
                defaultSignatures.add(
                    prc.ParentProductId + '_' + prc.ChildProductId
                );
            }
        }

        System.debug('Default parent-child signatures detected: ' + defaultSignatures);

        // 4. Delete or update default children using 2-pass consumable matching
        List<QuoteLineItem> toDelete = new List<QuoteLineItem>();
        List<QuoteLineItem> toUpdate = new List<QuoteLineItem>();

        // Create a deep copy of available fingerprints (List-based)
        Map<String, List<Map<String, Object>>> availableFingerprints =
            new Map<String, List<Map<String, Object>>>();
        for (String key : oldDefaultChildFingerprintData.keySet()) {
            availableFingerprints.put(key, new List<Map<String, Object>>(oldDefaultChildFingerprintData.get(key)));
        }

        
        Set<Id> matchedChildIds = new Set<Id>();
        List<Id> newDefaultChildIds = new List<Id>();

        // Collect new default child IDs that we need to process
        for (Id childQLIId : childToParentQLI.keySet()) {
            QuoteLineItem child = qliMap.get(childQLIId);
            QuoteLineItem parent = qliMap.get(childToParentQLI.get(childQLIId));
            if (child == null || parent == null) continue;

            String signature = parent.Product2Id + '_' + child.Product2Id;
            if (defaultSignatures.contains(signature)) {
                newDefaultChildIds.add(childQLIId);
            }
        }

        // =========================================================
        // PASS 1: Exact Match (Prioritize keeping correct config)
        // =========================================================
        for (Id childQLIId : newDefaultChildIds) {
            QuoteLineItem child = qliMap.get(childQLIId);
            QuoteLineItem parent = qliMap.get(childToParentQLI.get(childQLIId));
            
            Integer parentQty = parent.Quantity != null ? Integer.valueOf(parent.Quantity) : 1;
            Integer childQty = child.Quantity != null ? Integer.valueOf(child.Quantity) : 1;
            Decimal discount = child.Discount != null ? child.Discount.setScale(2) : 0.00;
            Integer childTerm = child.SubscriptionTerm != null ? Integer.valueOf(child.SubscriptionTerm) : null; 

            String fingerprint = parent.Product2Id + '|' + child.Product2Id + '|' + 
                               parentQty + '|' + childQty + '|' + discount + '|' + childTerm;

            if (availableFingerprints.containsKey(fingerprint) && 
                !availableFingerprints.get(fingerprint).isEmpty()) {
                // Pop first available entry from the list
                List<Map<String, Object>> entries = availableFingerprints.get(fingerprint);
                Map<String, Object> oldData = entries.remove(0);  // Consume first entry

                // Change For Product Name and Description
                Integer oldTerm = (Integer) oldData.get('SubscriptionTerm');
                String oldName = (String) oldData.get('Product_Name__c');
                String oldDesc = (String) oldData.get('Product_Description__c');

                matchedChildIds.add(childQLIId);
                
                System.debug('Pass 1 (Exact): Matched ' + fingerprint);

                // Check if update needed - now checks ALL fields that might need updating
                String sellingModel = child.PricebookEntry.ProductSellingModel.SellingModelType;
                Boolean needsTermUpdate = (sellingModel == 'TermDefined' || sellingModel == 'Evergreen') && 
                                          child.SubscriptionTerm != oldTerm;
                Boolean needsNameUpdate = child.Product_Name__c != oldName;
                Boolean needsDescUpdate = child.Product_Description__c != oldDesc;

                // Update if ANY field needs updating (not just SubscriptionTerm)
                if (needsTermUpdate || needsNameUpdate || needsDescUpdate) {
                    toUpdate.add(new QuoteLineItem(
                        Id = child.Id,
                        SubscriptionTerm = needsTermUpdate ? oldTerm : child.SubscriptionTerm,
                        Product_Name__c = oldName,
                        Product_Description__c = oldDesc,
                        EndDate = needsTermUpdate ? null : child.EndDate
                    )); 
                }
            }
        }

        // =========================================================
        // PASS 2: Fallback Match (Handle Qty changes or phantom duplicates)
        // =========================================================
        for (Id childQLIId : newDefaultChildIds) {
            if (matchedChildIds.contains(childQLIId)) continue; // Already matched in Pass 1

            QuoteLineItem child = qliMap.get(childQLIId);
            QuoteLineItem parent = qliMap.get(childToParentQLI.get(childQLIId));
            String fallbackKey = parent.Product2Id + '|' + child.Product2Id;
            
            String matchedFingerprint = null;
            
            // Look for any remaining fingerprint with matching parent|child that has entries
            for (String oldFP : availableFingerprints.keySet()) {
                if (oldFP.startsWith(fallbackKey + '|') && !availableFingerprints.get(oldFP).isEmpty()) {
                    matchedFingerprint = oldFP;
                    break;
                }
            }

            if (matchedFingerprint != null) {
                // Fallback match found - pop first entry from list
                List<Map<String, Object>> entries = availableFingerprints.get(matchedFingerprint);
                Map<String, Object> oldData = entries.remove(0);  // Consume first entry

                Integer oldTerm = (Integer) oldData.get('SubscriptionTerm');
                String oldName = (String) oldData.get('Product_Name__c');
                String oldDesc = (String) oldData.get('Product_Description__c');
               
                matchedChildIds.add(childQLIId);
                
                System.debug('Pass 2 (Fallback): Matched ' + matchedFingerprint + ' to ' + fallbackKey);

                // Check if update needed - now checks ALL fields that might need updating
                String sellingModel = child.PricebookEntry.ProductSellingModel.SellingModelType;
                Boolean needsTermUpdate = (sellingModel == 'TermDefined' || sellingModel == 'Evergreen') && 
                                          child.SubscriptionTerm != oldTerm;
                Boolean needsNameUpdate = child.Product_Name__c != oldName;
                Boolean needsDescUpdate = child.Product_Description__c != oldDesc;

                // Update if ANY field needs updating (not just SubscriptionTerm)
                if (needsTermUpdate || needsNameUpdate || needsDescUpdate) {
                    toUpdate.add(new QuoteLineItem(
                        Id = child.Id,
                        SubscriptionTerm = needsTermUpdate ? oldTerm : child.SubscriptionTerm,
                        Product_Name__c = oldName,
                        Product_Description__c = oldDesc,
                        EndDate = needsTermUpdate ? null : child.EndDate
                    ));
                }
            } else {
                // No match found in exact or fallback (and fingerprint pool is exhausted/empty)
                // This means this is an EXTRA/PHANTOM child (or user deleted it)
                System.debug('No match found for ' + fallbackKey + '. Identifying as DELETE or Phantom.');
                toDelete.add(child);
            }
        }

        if (!toDelete.isEmpty()) {
            System.debug('Deleting default child quote lines: ' + toDelete.size());
            delete toDelete;
        }

        if (!toUpdate.isEmpty()) {
            System.debug('Updating default child subscription terms: ' + toUpdate.size());
            update toUpdate;
        }

        // 5. Reprice after cleanup
        System.debug('Enqueuing pricing procedure for quote: ' + quoteId);
        if (!Test.isRunningTest()) {
                        System.enqueueJob(new CalloutPricingProcedure(quoteId));
		}
        // System.enqueueJob(new CalloutPricingProcedure(quoteId));
        // // update new Quote(
        // //     Id = quoteId,
        // //     Clone_In_Progress__c = false
        // // );
    }
}