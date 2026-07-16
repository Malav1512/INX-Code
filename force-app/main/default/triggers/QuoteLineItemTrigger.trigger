/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-06-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
trigger QuoteLineItemTrigger on QuoteLineItem (before insert,before update, after insert, after update, after delete, after undelete) {

    if(TriggerBypassUtil.bypassQLITrigger){
        return;
    }
    Set<Id> quoteIds = new Set<Id>();
    Set<Id> quoteLineItemIds = new Set<Id>();
	Set<Id> qliIdsForPriceUpdate = new Set<Id>();
    Set<Id> quoteIdsForCostUpdate = new Set<Id>();

    Boolean isRevenueCloudUser = CustomPermissionUtil.hasCustomPermission();

    /* ---------------- BEFORE INSERT ---------------- */
    if (Trigger.isBefore && Trigger.isInsert) {
        QuoteLineItemHelper.validateCustomizationProductAddition(Trigger.new);
        if (isRevenueCloudUser) {
            QuoteLineItemTriggerHandler.setSubscriptionTerm(Trigger.new);
        }
    }

    /* ---------------- BEFORE UPDATE ---------------- */
    if (Trigger.isBefore && Trigger.isUpdate && isRevenueCloudUser) {
        QuoteLineItemHelper.validateListPrice(Trigger.new);
    }

    /* ---------------- AFTER INSERT/UPDATE/UNDELETE ---------------- */
    if (Trigger.isAfter &&
        (Trigger.isInsert || Trigger.isUpdate || Trigger.isUndelete)) {

        for (QuoteLineItem qli : Trigger.new) {
            if (qli.QuoteId != null) {
                quoteIds.add(qli.QuoteId);
            }
            quoteLineItemIds.add(qli.Id);

             // ✅ COST LOGIC FOR ALL USERS
            QuoteLineItem oldQli = Trigger.isUpdate ? Trigger.oldMap.get(qli.Id) : null;

            if (
                Trigger.isInsert ||
                (oldQli != null && qli.TotalPrice != oldQli.TotalPrice)
            ) {
                if (qli.QuoteId != null) {
                    quoteIdsForCostUpdate.add(qli.QuoteId);
                }
            }
        }

        // Assign Sort Order ONLY when not coming from Queueable
        if (Trigger.isInsert &&
            isRevenueCloudUser &&
            !QuoteLineItemTriggerHandler.isQueueableUpdate) {

            QuoteLineItemTriggerHandler.assignSortOrder(Trigger.new);
        }
    }

    /* ---------------- AFTER DELETE ---------------- */
    if (Trigger.isDelete) {

        // Collect CLI Ids whose linked QLI is being deleted — we'll re-enable
        // them so the user can pick them again in the LWC.
        Set<Id> cliIdsToReEnable = new Set<Id>();

        for (QuoteLineItem qli : Trigger.old) {

            if (qli.QuoteId != null) {
                quoteIds.add(qli.QuoteId);
            }
            quoteLineItemIds.add(qli.Id);

            // COST LOGIC — unchanged
            if (qli.Customization_Line_Item__c == true) {
                quoteIdsForCostUpdate.add(qli.QuoteId);
            }

            // NEW — capture CLI to re-enable
            if (qli.Customization_Line_Item_Ref__c != null) {
                cliIdsToReEnable.add(qli.Customization_Line_Item_Ref__c);
            }
        }

        // NEW — flip Converted__c back to false in one DML
        if (!cliIdsToReEnable.isEmpty()) {
            QuoteLineItemHelper.reEnableCustomizationLineItems(cliIdsToReEnable);
        }
    }

    /* ---------------- Detect List Price Change ---------------- */
    if (Trigger.isAfter && Trigger.isUpdate && isRevenueCloudUser) {

        for (QuoteLineItem newQli : Trigger.new) {
            QuoteLineItem oldQli = Trigger.oldMap.get(newQli.Id);

            if (newQli.List_Price__c != oldQli.List_Price__c &&
                newQli.List_Price__c != null) {

                qliIdsForPriceUpdate.add(newQli.Id);
            }
        }
    }

    /* ---------------- Update Totals ---------------- */

    if (!quoteIds.isEmpty()) {
        if (isRevenueCloudUser) {
            QuoteLineItemHelper.updateQuoteTotalsRLM(quoteIds);
        } else {
            QuoteLineItemHelper.updateQuoteTotals(quoteIds);
        }
    }

    if (!quoteLineItemIds.isEmpty() && isRevenueCloudUser) {
        QuoteLineItemHelper.updateAggregatedTotalPrice(quoteLineItemIds);
    }

    if (!qliIdsForPriceUpdate.isEmpty() && isRevenueCloudUser) {
        QuoteLineItemHelper.updateUnitPriceFromListPrice(qliIdsForPriceUpdate);
    }

    if (!quoteIdsForCostUpdate.isEmpty()) {
        QuoteLineItemHelper.updateCustomizationCostFuture(
            new List<Id>(quoteIdsForCostUpdate)
        );
    }
}