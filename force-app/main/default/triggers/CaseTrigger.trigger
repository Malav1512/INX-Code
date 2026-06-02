trigger CaseTrigger on Case (after insert) {
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    Set<Id> customerAccountIds = new Set<Id>();
    Set<Id> userIdsToNotify = new Set<Id>();
    
    for (Case c : Trigger.new) {
        if (c.AccountId != null) {
            customerAccountIds.add(c.AccountId);
        }
        userIdsToNotify.add(c.CreatedById);
    }
    
    if (!customerAccountIds.isEmpty()) {
        Map<Id, Account> accMap = new Map<Id, Account>([
            SELECT Id, ParentId FROM Account WHERE Id IN :customerAccountIds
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
    
    for (Case c : Trigger.new) {
        for (Id uId : userIdsToNotify) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'New Case Created',
                Body__c = 'Case ' + c.Subject + ' (' + c.Priority + ' Priority) has been created successfully.',
                Priority__c = (c.Priority == 'High' || c.Priority == '3') ? 'High' : 'Medium',
                Type__c = 'Case',
                Target_Record_Id__c = c.Id,
                Is_Read__c = false
            ));
        }
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
}
