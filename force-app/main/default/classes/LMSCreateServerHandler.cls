public with sharing class LMSCreateServerHandler {

    public static void processApprovedServers(
        List<Server__c> newServers,
        Map<Id, Server__c> oldMap
    ) {

        Set<Id> approvedServerIds = new Set<Id>();
        Set<Id> rejectedServerIds = new Set<Id>();

        for(Server__c srv : newServers){

            Server__c oldSrv = oldMap.get(srv.Id);

            if(srv.LMS_Status__c == 'Approved'){
                if(oldSrv.LMS_Status__c != 'Approved' || hasServerFieldChanged(srv, oldSrv)){
                    approvedServerIds.add(srv.Id);
                }
            }
            if(
                oldSrv.LMS_Status__c != 'Rejected' &&
                srv.LMS_Status__c == 'Rejected'
            ){
                rejectedServerIds.add(srv.Id);
            }
        }

        // Call LMS API — admin manually approved
        if(!approvedServerIds.isEmpty()){
            System.enqueueJob(new LMSServerSyncQueueable(approvedServerIds, true));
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

    private static Boolean hasServerFieldChanged(Server__c newSrv, Server__c oldSrv) {
        return newSrv.Name != oldSrv.Name ||
               newSrv.MachineKey__c != oldSrv.MachineKey__c ||
               newSrv.Description__c != oldSrv.Description__c ||
               newSrv.ServerEnvironment__c != oldSrv.ServerEnvironment__c ||
               newSrv.OperatingSystem__c != oldSrv.OperatingSystem__c;
    }
}