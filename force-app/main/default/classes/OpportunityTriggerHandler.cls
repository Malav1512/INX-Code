/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 05-28-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public class OpportunityTriggerHandler {

    // Prevent recursion
    private static Boolean hasAlreadyRun = false;
    private static Boolean hasRunBefore = false;
    
    // New guard for PO Number → Order lookup logic
    private static Boolean hasRunPOOrderLogic = false;

    // BEFORE UPDATE: Reset Screening_Completed__c + NEW PO Number logic
    public static void handleBeforeUpdate(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        if (hasRunBefore) return;
        hasRunBefore = true;

        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);

            // CONDITION: Company_Focus_List__c changed TO 'Yes' AND Screening_Completed__c is true
            Boolean focusListChangedToYes = (
                (oldOpp.Focus_List__c == null || oldOpp.Focus_List__c != 'Yes') &&
                opp.Focus_List__c == 'Yes'
            );


            Boolean screeningWasTrue = (opp.Screening_Completed__c == true);
			//Boolean approvalApprovedfalse = (opp.Approval_Approved__c == false);
            if (focusListChangedToYes  && screeningWasTrue ) {
                opp.Screening_Completed__c = false;
				//opp.Approval_Approved__c=false;
            }

            Boolean focusListChangedToNo = (opp.Focus_List__c == 'No');
            if(focusListChangedToNo){
                opp.Company_Focus_List__c = '';
            }
           
        }

        // ================== NEW LOGIC: PO Number → Order__c Lookup ==================
        if (!hasRunPOOrderLogic) {
            hasRunPOOrderLogic = true;
            handlePOToOrderLookup(newList, oldMap);
        }
    }

    /**
     * @description Finds matching Order__c by checking the entered value against
     *              BOTH Purchase_Order_Number__c AND ERP_Order_ID__c on Order__c
     *              AND same Account (Billing_Account__c).
     *              Throws error if no matching Order is found on the same Account.
     */
    private static void handlePOToOrderLookup(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {

        // Step 1: Collect changed PO/ERP values with their AccountId
        Map<String, Id> valueToAccountMap = new Map<String, Id>();   // entered value → AccountId
        Map<Id, Opportunity> oppsNeedingCheck = new Map<Id, Opportunity>();

        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);

            String newValue = opp.Purchase_Order_Number__c;  // single field: PO or ERP Order ID
            String oldValue = (oldOpp != null) ? oldOpp.Purchase_Order_Number__c : null;

            if (newValue != null && newValue != oldValue) {
                if (opp.AccountId == null) {
                    opp.addError('Account is required when entering a Purchase Order Number or ERP Order ID.');
                    continue;
                }

                valueToAccountMap.put(newValue, opp.AccountId);
                oppsNeedingCheck.put(opp.Id, opp);
            }
        }

        if (valueToAccountMap.isEmpty()) {
            return;
        }

        // Step 2: Query Orders matching EITHER Purchase_Order_Number__c OR ERP_Order_ID__c
        Map<String, Order__c> valueToOrderMap = new Map<String, Order__c>();

        for (Order__c ord : [
            SELECT Id, Purchase_Order_Number__c, ERP_Order_ID__c, Billing_Account__c
            FROM Order__c
            WHERE Purchase_Order_Number__c IN :valueToAccountMap.keySet()
            OR ERP_Order_ID__c IN :valueToAccountMap.keySet()
        ]) {
            Id requiredAccountId;

            // Check if it matched via Purchase_Order_Number__c
            if (valueToAccountMap.containsKey(ord.Purchase_Order_Number__c)) {
                requiredAccountId = valueToAccountMap.get(ord.Purchase_Order_Number__c);
                if (ord.Billing_Account__c == requiredAccountId) {
                    valueToOrderMap.put(ord.Purchase_Order_Number__c, ord);
                }
            }

            // Check if it matched via ERP_Order_ID__c (only if not already mapped)
            if (valueToAccountMap.containsKey(ord.ERP_Order_ID__c)) {
                requiredAccountId = valueToAccountMap.get(ord.ERP_Order_ID__c);
                if (ord.Billing_Account__c == requiredAccountId && !valueToOrderMap.containsKey(ord.ERP_Order_ID__c)) {
                    valueToOrderMap.put(ord.ERP_Order_ID__c, ord);
                }
            }
        }

        // Step 3: Populate lookup or throw error
        for (Opportunity opp : oppsNeedingCheck.values()) {
            String enteredValue    = opp.Purchase_Order_Number__c;
            Order__c matchingOrder = valueToOrderMap.get(enteredValue);

            if (matchingOrder != null) {
                opp.ERP_Order__c = matchingOrder.Id;
            } else {
                opp.ERP_Order__c = null;
                opp.addError(
                    'Unable to link Order: The value "' + enteredValue + '" was not found as a PO Number or ERP Order ID ' +
                    'on any Order associated with the Account on this Opportunity. ' +
                    'Please ensure the Order belongs to the same Account, or create the Order first before updating the Opportunity.'
                );
            }
        }
    }

    // ================== AFTER UPDATE (unchanged) ==================
    public static void handleAfterUpdate(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        if (hasAlreadyRun) return;
        hasAlreadyRun = true;

        Set<Id> oppIdsToProcess = new Set<Id>();

        for (Opportunity opp : newList) {
            Opportunity oldOpp = oldMap.get(opp.Id);
            
            Boolean focusListChangedToNo = (opp.Focus_List__c == 'No');
            
            if (opp.CloseDate == null) continue;

            Boolean meetsCase2or3 = (
                opp.Focus_List__c == 'Yes' &&
                opp.B1_Q8__c == 'Yes' &&
                (opp.B1_Q8_Comment__c == '75%' || opp.B1_Q8_Comment__c == '100%') &&
                opp.Probability__c >= 70
            );
            
            // ↓↓↓ THIS IS THE FIX — add focusListJustChangedToYes ↓↓↓
            Boolean focusListJustChangedToYes = (
                opp.Focus_List__c == 'Yes' && 
                oldOpp.Focus_List__c != 'Yes'
            );

            Boolean meetsCase1 = (
                opp.Focus_List__c == 'Yes' &&
                (opp.Focus_List_Approved__c == true || focusListJustChangedToYes) && // ← KEY CHANGE
                opp.B1_Q8__c == 'Yes' &&
                (opp.B1_Q8_Comment__c == '25%' || opp.B1_Q8_Comment__c == '50%') &&
                opp.Probability__c >= 70
            );
            // ↑↑↑ END OF FIX ↑↑↑

            Boolean closeDateChanged = (opp.Focus_List__c == 'Yes' 
                                        && opp.CloseDate != oldOpp.CloseDate 
                                        && opp.Probability__c >= 70 
                                        && (opp.B1_Q8_Comment__c == '75%' || opp.B1_Q8_Comment__c == '100%'));
            
            if (meetsCase2or3 || closeDateChanged || focusListChangedToNo || meetsCase1) {
                oppIdsToProcess.add(opp.Id);
            }
        }
        
        if (!oppIdsToProcess.isEmpty()) {
            UpdateCompanyFocusListAction.updateFocusList(oppIdsToProcess);
        }
    }
}