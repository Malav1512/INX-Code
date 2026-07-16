public class RMADeviceDetailHandler {

    /**
     * Central method called by the trigger for all events.
     * Collects all affected Case IDs and recalculates custom_rma_number__c from scratch.
     *
     * @param newList   Trigger.new  (null on delete)
     * @param oldList   Trigger.old  (null on insert)
     */
    public static void syncRMANumbersToCase(
        List<RMA_Device_Detail__c> newList,
        List<RMA_Device_Detail__c> oldList
    ) {
        // ── Step 1: Collect all Case IDs affected by this transaction ──────────
        Set<Id> caseIds = new Set<Id>();

        if (newList != null) {
            for (RMA_Device_Detail__c rma : newList) {
                if (rma.Case__c != null) {
                    caseIds.add(rma.Case__c);
                }
            }
        }

        if (oldList != null) {
            for (RMA_Device_Detail__c rma : oldList) {
                // Capture old Case IDs too — handles re-parenting (Case__c changed)
                if (rma.Case__c != null) {
                    caseIds.add(rma.Case__c);
                }
            }
        }

        if (caseIds.isEmpty()) {
            return; // Nothing to sync
        }

        // ── Step 2: Query ALL active RMAs for those Cases in one SOQL call ────
        Map<Id, List<String>> caseToRMAIds = new Map<Id, List<String>>();

        // Pre-populate with empty lists so Cases with zero RMAs get cleared
        for (Id caseId : caseIds) {
            caseToRMAIds.put(caseId, new List<String>());
        }

        for (RMA_Device_Detail__c rma : [
            SELECT Id, RMA_ID__c, Case__c
            FROM   RMA_Device_Detail__c
            WHERE  Case__c IN :caseIds
            AND    RMA_ID__c != null
            ORDER BY RMA_ID__c ASC  // consistent ordering
        ]) {
            caseToRMAIds.get(rma.Case__c).add(rma.RMA_ID__c);
        }

        // ── Step 3: Build Case update records ────────────────────────────────
        List<Case> casesToUpdate = new List<Case>();

        for (Id caseId : caseToRMAIds.keySet()) {
            List<String> rmaIds = caseToRMAIds.get(caseId);

            // Deduplicate while preserving order
            List<String> uniqueRMAIds = deduplicateOrdered(rmaIds);

            Case c       = new Case(Id = caseId);
            c.custom_rma_number__c = uniqueRMAIds.isEmpty()
                              ? null
                              : String.join(uniqueRMAIds, ',');
            casesToUpdate.add(c);
        }

        // ── Step 4: Bulk update Cases with partial failure handling ───────────
        if (!casesToUpdate.isEmpty()) {
            List<Database.SaveResult> results =
                Database.update(casesToUpdate, false); // allOrNone = false

            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Database.Error err : results[i].getErrors()) {
                        System.debug(
                            LoggingLevel.ERROR,
                            'RMADeviceDetailHandler: Failed to update Case ' +
                            casesToUpdate[i].Id + ' — ' + err.getMessage()
                        );
                    }
                }
            }
        }
    }

    public class AssetRecallException extends Exception {}

    public static void handleAssetRecallUpdate(
        List<RMA_Device_Detail__c> newList,
        Map<Id, RMA_Device_Detail__c> oldMap
    ) {
        List<RMA_Device_Detail__c> eligibleRmas = new List<RMA_Device_Detail__c>();
        for (RMA_Device_Detail__c rma : newList) {
            if (rma.Type__c == 'Credit') {
                if (oldMap == null) {
                    eligibleRmas.add(rma);
                } else {
                    RMA_Device_Detail__c oldRma = oldMap.get(rma.Id);
                    if (oldRma.Type__c != 'Credit') {
                        eligibleRmas.add(rma);
                    }
                }
            }
        }

        if (eligibleRmas.isEmpty()) {
            return;
        }

        Set<String> allSerials = new Set<String>();
        Set<String> allSOIds = new Set<String>();
        for (RMA_Device_Detail__c rma : eligibleRmas) {
            if (String.isNotBlank(rma.Original_SO_Number__c)) {
                allSOIds.add(rma.Original_SO_Number__c.trim());
            }
            if (String.isNotBlank(rma.Device_Serial_Number__c)) {
                for (String s : rma.Device_Serial_Number__c.split(',')) {
                    if (String.isNotBlank(s)) {
                        allSerials.add(s.trim());
                    }
                }
            }
        }

        if (allSerials.isEmpty() || allSOIds.isEmpty()) {
            return;
        }

        List<Asset_Line_Item__c> alis = [
            SELECT Id, SerialNumber__c, Order__r.ERP_Order_ID__c, Recalled__c, Reason__c
            FROM Asset_Line_Item__c
            WHERE SerialNumber__c IN :allSerials
              AND Order__r.ERP_Order_ID__c IN :allSOIds
        ];

        Map<String, Asset_Line_Item__c> aliMap = new Map<String, Asset_Line_Item__c>();
        for (Asset_Line_Item__c ali : alis) {
            String key = ali.SerialNumber__c + '_' + ali.Order__r.ERP_Order_ID__c;
            aliMap.put(key, ali);
        }

        List<Asset_Line_Item__c> toUpdate = new List<Asset_Line_Item__c>();

        for (RMA_Device_Detail__c rma : eligibleRmas) {
            String so = String.isNotBlank(rma.Original_SO_Number__c) ? rma.Original_SO_Number__c.trim() : '';
            if (String.isBlank(so)) continue;

            List<String> rmaSerials = new List<String>();
            if (String.isNotBlank(rma.Device_Serial_Number__c)) {
                for (String s : rma.Device_Serial_Number__c.split(',')) {
                    if (String.isNotBlank(s)) {
                        rmaSerials.add(s.trim());
                    }
                }
            }

            for (String serial : rmaSerials) {
                String key = serial + '_' + so;
                if (aliMap.containsKey(key)) {
                    Asset_Line_Item__c ali = aliMap.get(key);
                    ali.Recalled__c = true;
                    ali.Reason__c = 'Return to Credit';
                    toUpdate.add(ali);
                } else {
                    throw new AssetRecallException(
                        'No matching Asset Line Item found in system for Serial: ' + serial + ', SO: ' + rma.Original_SO_Number__c
                    );
                }
            }
        }

        if (!toUpdate.isEmpty()) {
            try {
                Map<Id, Asset_Line_Item__c> dedupeUpdateMap = new Map<Id, Asset_Line_Item__c>(toUpdate);
                update dedupeUpdateMap.values();
            } catch (Exception e) {
                throw new AssetRecallException(
                    'Failed to update matching Asset Line Item records: ' + e.getMessage()
                );
            }
        }
    }

    // ── Private helper: remove duplicates, keep first occurrence ──────────────
    private static List<String> deduplicateOrdered(List<String> input) {
        Set<String>  seen   = new Set<String>();
        List<String> result = new List<String>();
        for (String val : input) {
            if (seen.add(val)) { // add() returns false if already present
                result.add(val);
            }
        }
        return result;
    }

    /**
     * Sets the Salesforce_Origin_Flag__c field based on the Source__c value.
     */
    public static void setOriginFlag(List<RMA_Device_Detail__c> newList) {
        for (RMA_Device_Detail__c rma : newList) {
            if (rma.Source__c == 'ERP') {
                rma.Salesforce_Origin_Flag__c = false;
                rma.Approval_Status__c = 'Approve';
            } else {
                rma.Salesforce_Origin_Flag__c = true;
            }
        }
    }
}