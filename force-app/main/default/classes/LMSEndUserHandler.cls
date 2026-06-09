public with sharing class LMSEndUserHandler {

    public static void processApprovedAccounts(
        List<Account> newAccounts,
        Map<Id,Account> oldMap
    ) {

        Set<Id> approvedAccountIds = new Set<Id>();
        Set<Id> rejectedAccountIds = new Set<Id>();

        for(Account acc : newAccounts){

            Account oldAcc = oldMap.get(acc.Id);

            if(
                oldAcc.LMS_Status__c != 'Approved' &&
                acc.LMS_Status__c == 'Approved'
            ){
                approvedAccountIds.add(acc.Id);
            }
            if(
                oldAcc.LMS_Status__c != 'Rejected' &&
                acc.LMS_Status__c == 'Rejected'
            ){
                rejectedAccountIds.add(acc.Id);
            }
        }

        // Call LMS API
        if(!approvedAccountIds.isEmpty()){

            System.enqueueJob(
                new LMSEndUserSyncQueueable(
                    approvedAccountIds
                )
            );
        }

        // Send rejection email + delete account
        if(!rejectedAccountIds.isEmpty()){

            System.enqueueJob(
                new LMSEndUserRejectedQueueable(
                    rejectedAccountIds
                )
            );
        }
    }
}