public with sharing class LMSCreateServerHandler {

    public static void processApprovedServers(
        List<Server__c> newServers,
        Map<Id, Server__c> oldMap
    ) {

        Set<Id> approvedServerIds = new Set<Id>();
        Set<Id> rejectedServerIds = new Set<Id>();

        for(Server__c acc : newServers){

            Server__c oldAcc = oldMap.get(acc.Id);

            if(
                oldAcc.LMS_Status__c != 'Approved' &&
                acc.LMS_Status__c == 'Approved'
            ){
                approvedServerIds.add(acc.Id);
            }
            if(
                oldAcc.LMS_Status__c != 'Rejected' &&
                acc.LMS_Status__c == 'Rejected'
            ){
                rejectedServerIds.add(acc.Id);
            }
        }

        // Call LMS API
        if(!approvedServerIds.isEmpty()){

            System.enqueueJob(
                new LMSServerSyncQueueable(
                    approvedServerIds
                )
            );
        }

        // Send rejection email + delete account
        if(!rejectedServerIds.isEmpty()){

            System.enqueueJob(
                new LMSServerRejectedQueueable(
                    rejectedServerIds
                )
            );
        }
    }
}