trigger CustomizationLineItemTrigger on Customization_Line_Item__c (before insert) {

    Decimal stdRate = Decimal.valueOf(Label.Standard_Rate);

    // 1. Collect Quote and Proposal details of incoming records
    Set<Id> quoteIds = new Set<Id>();
    Set<String> proposals = new Set<String>();
    List<Customization_Line_Item__c> itemsToProcess = new List<Customization_Line_Item__c>();

    for (Customization_Line_Item__c item : Trigger.new) {
        // Default Standard Rates
        if (item.Standard_Rate__c == null) {
            item.Standard_Rate__c = stdRate;
        }
        if (item.Rates__c == null) {
            item.Rates__c = stdRate;
        }

        // Only process for mapping number generation if it's blank
        if (String.isBlank(item.Line_Item_No__c) && item.Quote__c != null && String.isNotBlank(item.Proposal__c)) {
            quoteIds.add(item.Quote__c);
            proposals.add(item.Proposal__c);
            itemsToProcess.add(item);
        }
    }

    if (!itemsToProcess.isEmpty()) {
        // 2. Query existing records to find the maximum suffix number per (Quote, Proposal)
        Map<String, Integer> maxSeqMap = new Map<String, Integer>();

        for (Customization_Line_Item__c existing : [
            SELECT Quote__c, Proposal__c, Line_Item_No__c
            FROM Customization_Line_Item__c
            WHERE Quote__c IN :quoteIds
              AND Proposal__c IN :proposals
              AND Line_Item_No__c != null
        ]) {
            String key = existing.Quote__c + '_' + existing.Proposal__c;
            String suffix = existing.Line_Item_No__c.substringAfterLast('_');
            if (String.isNotBlank(suffix) && suffix.isNumeric()) {
                Integer seq = Integer.valueOf(suffix);
                Integer currentMax = maxSeqMap.get(key);
                if (currentMax == null || seq > currentMax) {
                    maxSeqMap.put(key, seq);
                }
            }
        }

        // 3. Assign sequential Line_Item_No__c to the new records
        for (Customization_Line_Item__c item : itemsToProcess) {
            String key = item.Quote__c + '_' + item.Proposal__c;
            Integer maxSeq = maxSeqMap.get(key);
            if (maxSeq == null) {
                maxSeq = 0;
            }
            maxSeq++;
            maxSeqMap.put(key, maxSeq);

            item.Line_Item_No__c = 'Proposal' + item.Proposal__c + '_' + maxSeq;
        }
    }
}