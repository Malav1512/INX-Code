trigger ContactTrigger on Contact (after insert, after update, after delete, after undelete) {
    Set<Id> accountIds = new Set<Id>();
    if (Trigger.isInsert || Trigger.isUndelete) {
        for (Contact c : Trigger.new) {
            if (c.AccountId != null) {
                accountIds.add(c.AccountId);
            }
        }
    }
    if (Trigger.isUpdate) {
        for (Contact c : Trigger.new) {
            Contact oldC = Trigger.oldMap.get(c.Id);
            Boolean hasChanged = (c.AccountId != oldC.AccountId) ||
                                 (c.FirstName != oldC.FirstName) ||
                                 (c.MiddleName__c != oldC.MiddleName__c) ||
                                 (c.LastName != oldC.LastName) ||
                                 (c.Email != oldC.Email) ||
                                 (c.Title != oldC.Title) ||
                                 (c.MobilePhone != oldC.MobilePhone) ||
                                 (c.Phone != oldC.Phone);
            if (hasChanged) {
                if (c.AccountId != null) {
                    accountIds.add(c.AccountId);
                }
                if (oldC.AccountId != null && oldC.AccountId != c.AccountId) {
                    accountIds.add(oldC.AccountId);
                }
            }
        }
    }
    if (Trigger.isDelete) {
        for (Contact c : Trigger.old) {
            if (c.AccountId != null) {
                accountIds.add(c.AccountId);
            }
        }
    }
    
    if (!accountIds.isEmpty()) {
        LMSEndUserHandler.enqueueSyncForAccounts(accountIds);
    }
}