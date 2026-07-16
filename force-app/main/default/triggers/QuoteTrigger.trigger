/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-08-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
trigger QuoteTrigger on Quote (before insert, before update, after insert, after update) {
    

    if (TriggerBypassUtil.bypassQuoteTrigger) {
        return;
    }
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            QuoteNumberGenerator.generateQuoteNumbers(Trigger.new);
           // QuoteTriggerHandler.generateIPQNumbers(Trigger.new);
            //QuoteTriggerHandler.syncAccountFieldsToQuote(Trigger.new, null);   // NEW
        }

        if (Trigger.isUpdate) {
            QuotePDFVersionHandler.handlePDFVersioning(Trigger.new, Trigger.oldMap);  
            QuoteTriggerHandler.syncIPQAwardStatusToSubStage(Trigger.oldMap, Trigger.new);   
            //QuoteTriggerHandler.syncAccountFieldsToQuote(Trigger.new, Trigger.oldMap);     
        }
    }

    if (Trigger.isAfter) {
        Set<Id> contactIds = new Set<Id>();

        if (Trigger.isInsert) {
            for (Quote q : Trigger.new) {
                if (q.ContactId != null) {
                    contactIds.add(q.ContactId);
                }
            }
        } else if (Trigger.isUpdate) {
            for (Quote q : Trigger.new) {
                Quote oldQ = Trigger.oldMap.get(q.Id);
                if (q.ContactId != null && q.ContactId != oldQ.ContactId) {
                    contactIds.add(q.ContactId);
                }
            }
        }

        if (!contactIds.isEmpty()) {
            ContactReferenceHelper.activateContacts(contactIds);
        }
    }

    if (Trigger.isAfter && Trigger.isUpdate && !QuoteTriggerHandler.hasRun) {
        System.debug('Inside after update trigger');
        QuoteTriggerHandler.hasRun = true;
        
        Boolean isRevenueCloudUser = CustomPermissionUtil.hasCustomPermission();

        if (isRevenueCloudUser) {            
             //  Collect Quote Ids where Lumpsum changed
            Set<Id> quoteIdsForRecalc = new Set<Id>();

            for (Quote q : Trigger.new) {
                Quote oldQ = Trigger.oldMap.get(q.Id);

                if (q.LumpsumDiscount__c != oldQ.LumpsumDiscount__c) {
                    quoteIdsForRecalc.add(q.Id);
                }
            }

            QuoteTriggerHandler.handleClosedWonSync(Trigger.oldMap, Trigger.new);
            QuoteTriggerHandler.evaluateApprovalRLM(Trigger.oldMap, Trigger.new);
            QuoteTriggerHandler.handleIPQApprovalCompletion(Trigger.oldMap, Trigger.new);
             QuoteTriggerHandler.handleStageEmail(Trigger.oldMap, Trigger.new);

            //  Recalculate only for RLM users
            if (!quoteIdsForRecalc.isEmpty()) {
                QuoteLineItemHelper.updateQuoteTotalsRLM(quoteIdsForRecalc);
            }
        }
        else{
            QuoteTriggerHandler.evaluateApprovalSALES(Trigger.oldMap, Trigger.new);
            QuoteTriggerHandler.handleIPQApprovalCompletion(Trigger.oldMap, Trigger.new);
            QuoteTriggerHandler.handleStageEmail(Trigger.oldMap, Trigger.new);
        }
}    
}