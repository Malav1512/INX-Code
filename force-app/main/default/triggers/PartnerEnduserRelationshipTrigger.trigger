trigger PartnerEnduserRelationshipTrigger on Partner_Enduser_Relationship__c (after update) {
    if (LMSEndUserHandler.isSyncing) {
        return;
    }
    Set<Id> partnerAccountIds = new Set<Id>();
    List<Partner_Enduser_Relationship__c> eligibleRels = new List<Partner_Enduser_Relationship__c>();
    
    for (Partner_Enduser_Relationship__c rel : Trigger.new) {
        if (rel.Partner_Account__c != null && rel.End_User_Account__c != null) {
            Partner_Enduser_Relationship__c oldRel = Trigger.oldMap.get(rel.Id);
            if (oldRel.Partner_Account__c != rel.Partner_Account__c) {
                eligibleRels.add(rel);
                partnerAccountIds.add(rel.Partner_Account__c);
            }
        }
    }
    
    if (eligibleRels.isEmpty()) {
        return;
    }
    
    // Query active partner users under those partner accounts
    Map<Id, List<Id>> partnerToUsers = new Map<Id, List<Id>>();
    for (User u : [
        SELECT Id, AccountId 
        FROM User 
        WHERE AccountId IN :partnerAccountIds 
        AND IsActive = true
    ]) {
        if (!partnerToUsers.containsKey(u.AccountId)) {
            partnerToUsers.put(u.AccountId, new List<Id>());
        }
        partnerToUsers.get(u.AccountId).add(u.Id);
    }
    
    // Get End User Account Names to build clear notification bodies
    Set<Id> endUserAccIds = new Set<Id>();
    for (Partner_Enduser_Relationship__c rel : eligibleRels) {
        endUserAccIds.add(rel.End_User_Account__c);
    }
    Map<Id, Account> endUserMap = new Map<Id, Account>([
        SELECT Id, Name FROM Account WHERE Id IN :endUserAccIds
    ]);
    
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    Map<Id, Account> accountsToUpdateMap = new Map<Id, Account>();
    
    for (Partner_Enduser_Relationship__c rel : eligibleRels) {
        if (partnerToUsers.containsKey(rel.Partner_Account__c)) {
            String accName = endUserMap.containsKey(rel.End_User_Account__c) 
                ? endUserMap.get(rel.End_User_Account__c).Name 
                : 'Customer';
                
            for (Id uId : partnerToUsers.get(rel.Partner_Account__c)) {
                newNotifs.add(new Portal_Notification__c(
                    User__c = uId,
                    Title__c = 'Customer Transferred',
                    Body__c = 'Customer ' + accName + ' has been transferred to your account.',
                    Priority__c = 'Medium',
                    Type__c = 'Customer',
                    Target_Record_Id__c = rel.End_User_Account__c,
                    Is_Read__c = false
                ));
            }
        }
        
        // Deduplicate parent updates using a Map
        accountsToUpdateMap.put(rel.End_User_Account__c, new Account(
            Id = rel.End_User_Account__c,
            ParentId = rel.Partner_Account__c
        ));
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
    
    if (!accountsToUpdateMap.isEmpty()) {
        update accountsToUpdateMap.values();
    }
}