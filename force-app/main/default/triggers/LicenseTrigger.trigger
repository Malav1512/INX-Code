trigger LicenseTrigger on License__c (after insert) {
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    Set<Id> serverIds = new Set<Id>();
    Set<Id> userIdsToNotify = new Set<Id>();
    
    for (License__c l : Trigger.new) {
        if (l.Server__c != null) {
            serverIds.add(l.Server__c);
        }
        userIdsToNotify.add(l.CreatedById);
    }
    
    if (!serverIds.isEmpty()) {
        Map<Id, Server__c> srvMap = new Map<Id, Server__c>([
            SELECT Id, Account__c, Account__r.ParentId FROM Server__c WHERE Id IN :serverIds
        ]);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Server__c s : srvMap.values()) {
            if (s.Account__c != null) {
                if (s.Account__r.ParentId != null) {
                    partnerAccountIds.add(s.Account__r.ParentId);
                } else {
                    partnerAccountIds.add(s.Account__c);
                }
            }
        }
        
        for (User u : [SELECT Id FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
            userIdsToNotify.add(u.Id);
        }
    }
    
    for (License__c l : Trigger.new) {
        for (Id uId : userIdsToNotify) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'New License Generated',
                Body__c = 'License ' + l.Name + ' has been provisioned successfully.',
                Priority__c = 'Medium',
                Type__c = 'License',
                Target_Record_Id__c = l.Id,
                Is_Read__c = false
            ));
        }
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
}
