trigger ServerTrigger on Server__c (after insert,after update) {
   
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
     List<Partner_Enduser_Relationship__c> partnerRelationships = New List<Partner_Enduser_Relationship__c>();
    Set<Id> accountIds = new Set<Id>();
    Set<Id> userIdsToNotify = new Set<Id>();
    
    for (Server__c s : Trigger.new) {
        if (s.Account__c != null) {
            accountIds.add(s.Account__c);
        }
        userIdsToNotify.add(s.CreatedById);
    }
    
    if (!accountIds.isEmpty()) {
        partnerRelationships =[SELECT Id,
                        LMS_End_User_Id__c
                    FROM Partner_Enduser_Relationship__c
                    WHERE End_User_Account__c IN : accountIds AND LMS_End_User_Id__c!=null
                    LIMIT 1];
        Map<Id, Account> accMap = new Map<Id, Account>([
            SELECT Id, ParentId FROM Account WHERE Id IN :accountIds
        ]);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Account a : accMap.values()) {
            if (a.ParentId != null) {
                partnerAccountIds.add(a.ParentId);
            } else {
                partnerAccountIds.add(a.Id);
            }
        }
        
        for (User u : [SELECT Id FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
            userIdsToNotify.add(u.Id);
        }
    }
    
    for (Server__c s : Trigger.new) {
        for (Id uId : userIdsToNotify) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'New Server Registered',
                Body__c = 'Server ' + s.Name + ' has been registered successfully.',
                Priority__c = 'Medium',
                Type__c = 'Server',
                Target_Record_Id__c = s.Id,
                Is_Read__c = false
            ));
        }
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
    if(!partnerRelationships.isEmpty()){
    if (Trigger.isAfter && Trigger.isUpdate) {
        LMSCreateServerHandler.processApprovedServers(
            Trigger.new,
            Trigger.oldMap
        );
    }
    }
   
}