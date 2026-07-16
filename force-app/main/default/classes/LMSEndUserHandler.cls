/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-18-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class LMSEndUserHandler {

    public static Boolean isSyncing = false;

    // Account fields that are part of the LMS payload.
    // If any of these change on an already-approved Account, we re-sync to LMS.
    private static final Set<String> TRACKED_FIELDS = new Set<String>{
        'Name',
        'aliasName__c',
        'LMS_Customization__c',
        'BillingCity',
        'BillingStreet',
        'BillingCountry',
        'Region__c',
        'LMS_User_Count__c'
    };

    public static void processApprovedAccounts(List<Account> newAccounts,Map<Id,Account> oldMap) {
        if (isSyncing) {
            return;
        }

        Set<Id> approvedAccountIds = new Set<Id>();
        Set<Id> rejectedAccountIds = new Set<Id>();
        Set<Id> reSyncAccountIds   = new Set<Id>();

        for(Account acc : newAccounts){
            Account oldAcc = oldMap.get(acc.Id);
            // First-time approval
            if(oldAcc.LMS_Status__c != 'Approved' && acc.LMS_Status__c == 'Approved'){
                approvedAccountIds.add(acc.Id);
            }
            // Already approved → check if any payload field changed
            else if (oldAcc.LMS_Status__c == 'Approved' && acc.LMS_Status__c == 'Approved'
                    && String.isNotBlank(acc.LMS_End_User_Id__c) && hasTrackedFieldChanged(acc, oldAcc)) {
                reSyncAccountIds.add(acc.Id);
            }
            //Reject
            if(oldAcc.LMS_Status__c != 'Rejected' && acc.LMS_Status__c == 'Rejected'){
                rejectedAccountIds.add(acc.Id);
            }
        }

        // Call LMS API — first-time manual approval by admin
        if(!approvedAccountIds.isEmpty()){
            System.enqueueJob(new LMSEndUserSyncQueueable(approvedAccountIds, true));
        }

        // Call LMS API — payload field updates on already-approved accounts (admin re-saved)
        if (!reSyncAccountIds.isEmpty()) {
            System.enqueueJob(new LMSEndUserSyncQueueable(reSyncAccountIds, true));
        }

        // Send rejection email + delete account
        if(!rejectedAccountIds.isEmpty()){
            System.enqueueJob(new LMSEndUserRejectedQueueable(rejectedAccountIds));
        }
    }

    private static Boolean hasTrackedFieldChanged(Account newAcc, Account oldAcc) {
        for (String fieldName : TRACKED_FIELDS) {
            if (newAcc.get(fieldName) != oldAcc.get(fieldName)) {
                return true;
            }
        }
        return false;
    }

    public static void enqueueSyncForAccounts(Set<Id> accountIds) {
        if (isSyncing) {
            return;
        }
        Set<Id> approvedAccountIds = new Set<Id>();
        for (Account acc : [
            SELECT Id, LMS_Status__c, LMS_End_User_Id__c 
            FROM Account 
            WHERE Id IN :accountIds
        ]) {
            if (String.isNotBlank(acc.LMS_End_User_Id__c) || acc.LMS_Status__c == 'Approved') {
                approvedAccountIds.add(acc.Id);
            }
        }
        if (!approvedAccountIds.isEmpty()) {
            System.enqueueJob(new LMSEndUserSyncQueueable(approvedAccountIds, true));
        }
    }

    public static Boolean hasAutoApproval(Id partnerAccountId) {
        if (partnerAccountId == null) {
            return false;
        }
        List<Partner_Module_Access__c> access = [
            SELECT Enabled__c 
            FROM Partner_Module_Access__c 
            WHERE Account__c = :partnerAccountId 
            AND Portal_Module__r.API_Name__c = 'auto_approval'
            AND Portal_Module__r.Is_Active__c = true
            LIMIT 1
        ];
        return !access.isEmpty() && access[0].Enabled__c == true;
    }
}