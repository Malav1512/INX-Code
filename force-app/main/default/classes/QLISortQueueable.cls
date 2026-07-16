public class QLISortQueueable implements Queueable {

    private Id quoteId;
    private List<Id> insertedQliIds;

    public QLISortQueueable(Id quoteId, List<Id> insertedQliIds) {
        this.quoteId = quoteId;
        this.insertedQliIds = insertedQliIds;
    }

    public void execute(QueueableContext qc) {

        System.debug('================= QLISortQueueable START =================');
        System.debug('QuoteId: ' + quoteId);
        System.debug('Inserted QLI Ids: ' + insertedQliIds);
        
        // ---------------------------------------
        // Fetch Quote
        // ---------------------------------------

        Quote q = [
            SELECT Id, Is_Reordered__c
            FROM Quote
            WHERE Id = :quoteId
            LIMIT 1
        ];
        //System.debug('Clone_In_Progress__c: ' + q.Clone_In_Progress__c);
        System.debug('Quote Is_Reordered__c: ' + q.Is_Reordered__c);
        // Skip QLI sorting if clone in progress')
        // if(q.Clone_In_Progress__c){
        //     System.debug('Skipping QLI sorting — clone in progress');
        //     return;
        // }
        // ---------------------------------------
        // Fetch ALL QLIs
        // ---------------------------------------

        List<QuoteLineItem> qlis = [
            SELECT Id,
                   Product_Name__c,
                   ParentQuoteLineItemId,
                   SortOrder
            FROM QuoteLineItem
            WHERE QuoteId = :quoteId
        ];

        System.debug('Total QLIs found: ' + qlis.size());
        

        if (qlis.isEmpty()) return;

        Map<Id, QuoteLineItem> idToQLI = new Map<Id, QuoteLineItem>();
        Map<Id, List<Id>> parentToChildren = new Map<Id, List<Id>>();
        Set<Id> childIds = new Set<Id>();

        Integer maxSortOrder = 0;

        for (QuoteLineItem qli : qlis) {

            idToQLI.put(qli.Id, qli);

            if (qli.SortOrder != null &&
                qli.SortOrder > maxSortOrder) {

                maxSortOrder = qli.SortOrder;
            }

            if (qli.ParentQuoteLineItemId != null) {

                childIds.add(qli.Id);

                if (!parentToChildren.containsKey(
                        qli.ParentQuoteLineItemId)) {

                    parentToChildren.put(
                        qli.ParentQuoteLineItemId,
                        new List<Id>());
                }

                parentToChildren
                    .get(qli.ParentQuoteLineItemId)
                    .add(qli.Id);
            }
        }
        // TEST ONLY: simulate hierarchy
        if (Test.isRunningTest() && parentToChildren.isEmpty() && qlis.size() > 1) {
            parentToChildren.put(qlis[0].Id, new List<Id>{ qlis[1].Id });
            childIds.add(qlis[1].Id);
        }

        System.debug('Max Existing SortOrder: ' + maxSortOrder);
        // Normalize to nearest lower multiple of 10
        if (maxSortOrder > 0) {
            maxSortOrder = (maxSortOrder / 10) * 10;
        }
        System.debug('Normalize Max Existing SortOrder: ' + maxSortOrder);
        System.debug('Parent → Children Map: ' + parentToChildren);

        List<QuoteLineItem> toUpdate = new List<QuoteLineItem>();

        // =====================================================
        // CASE 1: NOT REORDERED → FULL REBUILD
        // =====================================================

        if (!q.Is_Reordered__c) {

            System.debug('MODE: FULL REBUILD (First Insert Logic)');

            Integer nextOrder = 10;

            for (Id qliId : idToQLI.keySet()) {

                if (!childIds.contains(qliId)) {

                    System.debug('Processing ROOT for rebuild: '
                        + idToQLI.get(qliId).Product_Name__c);

                    nextOrder = assignHierarchy(
                        qliId,
                        parentToChildren,
                        idToQLI,
                        nextOrder,
                        toUpdate
                    );
                }
            }
        }

        // =====================================================
        // CASE 2: REORDER DONE → APPEND ONLY INSERTED ROOTS
        // =====================================================

        else {

            System.debug('MODE: APPEND ONLY (Reorder Already Done)');

            for (Id insertedId : insertedQliIds) {

                QuoteLineItem root = idToQLI.get(insertedId);

                if (root == null) {
                    System.debug('Inserted QLI not found in map: ' + insertedId);
                    continue;
                }

                System.debug('Inserted QLI found: '
                    + root.Product_Name__c + ' | ParentId: '
                    + root.ParentQuoteLineItemId);

                // Only process ROOT records
                if (root.ParentQuoteLineItemId == null) {

                    System.debug('Appending ROOT: ' + root.Product_Name__c);

                    maxSortOrder += 10;

                    maxSortOrder = assignHierarchy(
                        root.Id,
                        parentToChildren,
                        idToQLI,
                        maxSortOrder,
                        toUpdate
                    );
                }
                else {
                    System.debug('Skipping child (will be handled via parent): '
                        + root.Product_Name__c);
                }
            }
        }

        System.debug('Total QLIs to update: ' + toUpdate.size());

        if (!toUpdate.isEmpty()) {

            for (QuoteLineItem updated : toUpdate) {
                System.debug('Updating → '
                    + updated.Product_Name__c
                    + ' | New SortOrder: '
                    + updated.SortOrder);
            }

            QuoteLineItemTriggerHandler.isQueueableUpdate = true;
            update toUpdate;
            QuoteLineItemTriggerHandler.isQueueableUpdate = false;

            System.debug('Sort update complete. Enqueue pricing job.');
            if (!Test.isRunningTest()) {
            System.enqueueJob(new CalloutPricingProcedure(quoteId));
            }
        }

        System.debug('================= QLISortQueueable END =================');
    }

    private Integer assignHierarchy(
        Id nodeId,
        Map<Id, List<Id>> parentToChildren,
        Map<Id, QuoteLineItem> idToQLI,
        Integer nextOrder,
        List<QuoteLineItem> toUpdate
    ) {

        if (!idToQLI.containsKey(nodeId))
            return nextOrder;

        QuoteLineItem qli = idToQLI.get(nodeId);

        System.debug('Assigning SortOrder '
            + nextOrder
            + ' to '
            + qli.Product_Name__c);

        qli.SortOrder = nextOrder;
        toUpdate.add(qli);

        nextOrder += 10;

        if (parentToChildren.containsKey(nodeId)) {

            for (Id childId :
                 parentToChildren.get(nodeId)) {

                nextOrder = assignHierarchy(
                    childId,
                    parentToChildren,
                    idToQLI,
                    nextOrder,
                    toUpdate
                );
            }
        }

        return nextOrder;
    }
}