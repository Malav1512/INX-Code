trigger AccountTrigger on Account (after insert) {
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    Set<Id> partnerAccountIds = new Set<Id>();
    Set<Id> userIdsToNotify = new Set<Id>();
    
    for (Account acc : Trigger.new) {
        if (acc.ParentId != null) {
            partnerAccountIds.add(acc.ParentId);
        }
        userIdsToNotify.add(acc.CreatedById);
    }
    
    if (!partnerAccountIds.isEmpty()) {
        for (User u : [SELECT Id FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
            userIdsToNotify.add(u.Id);
        }
    }
    
    for (Account acc : Trigger.new) {
        for (Id uId : userIdsToNotify) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'New Customer Created',
                Body__c = 'Customer ' + acc.Name + ' has been successfully added to your account.',
                Priority__c = 'Medium',
                Type__c = 'General',
                Target_Record_Id__c = acc.Id,
                Is_Read__c = false
            ));
        }
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
}
