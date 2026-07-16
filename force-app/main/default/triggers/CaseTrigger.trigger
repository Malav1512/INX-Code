trigger CaseTrigger on Case (after insert, after update) {
    // 1. Contact Activation Logic
    Set<Id> contactIds = new Set<Id>();

    if (Trigger.isInsert) {
        for (Case c : Trigger.new) {
            if (c.ContactId != null) {
                contactIds.add(c.ContactId);
            }
        }
    } else if (Trigger.isUpdate) {
        for (Case c : Trigger.new) {
            Case oldC = Trigger.oldMap.get(c.Id);
            if (c.ContactId != null && c.ContactId != oldC.ContactId) {
                contactIds.add(c.ContactId);
            }
        }
    }

    if (!contactIds.isEmpty()) {
        ContactReferenceHelper.activateContacts(contactIds);
    }

    // 2. Portal Notification Logic
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    
    List<Case> casesToNotifyInsert = new List<Case>();
    List<Case> casesToNotifyUpdate = new List<Case>();
    Set<Id> allRelevantAccountIds = new Set<Id>();
    
    if (Trigger.isInsert) {
        casesToNotifyInsert = Trigger.new;
    } else if (Trigger.isUpdate) {
        for (Case c : Trigger.new) {
            Case oldC = Trigger.oldMap.get(c.Id);
            if (c.Status != oldC.Status) {
                casesToNotifyUpdate.add(c);
            }
        }
    }
    
    List<Case> allCasesToNotify = new List<Case>();
    allCasesToNotify.addAll(casesToNotifyInsert);
    allCasesToNotify.addAll(casesToNotifyUpdate);
    
    if (allCasesToNotify.isEmpty()) {
        return;
    }
    
    for (Case c : allCasesToNotify) {
        if (c.AccountId != null) {
            allRelevantAccountIds.add(c.AccountId);
        }
    }
    
    Map<Id, Set<Id>> accountToUsersMap = new Map<Id, Set<Id>>();
    if (!allRelevantAccountIds.isEmpty()) {
        Map<Id, Account> accMap = new Map<Id, Account>([
            SELECT Id, ParentId FROM Account WHERE Id IN :allRelevantAccountIds
        ]);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Account a : accMap.values()) {
            if (a.ParentId != null) {
                partnerAccountIds.add(a.ParentId);
            } else {
                partnerAccountIds.add(a.Id);
            }
        }
        
        List<User> partnerUsers = [SELECT Id, AccountId FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true];
        Map<Id, Set<Id>> partnerAccToUsers = new Map<Id, Set<Id>>();
        for (User u : partnerUsers) {
            if (!partnerAccToUsers.containsKey(u.AccountId)) {
                partnerAccToUsers.put(u.AccountId, new Set<Id>());
            }
            partnerAccToUsers.get(u.AccountId).add(u.Id);
        }
        
        for (Account a : accMap.values()) {
            Id partnerId = a.ParentId != null ? a.ParentId : a.Id;
            Set<Id> pUsers = partnerAccToUsers.get(partnerId);
            if (pUsers != null) {
                accountToUsersMap.put(a.Id, pUsers);
            }
        }
    }
    
    for (Case c : casesToNotifyInsert) {
        Set<Id> caseUsers = new Set<Id>();
        if (c.CreatedById != null) {
            caseUsers.add(c.CreatedById);
        }
        if (c.AccountId != null && accountToUsersMap.containsKey(c.AccountId)) {
            caseUsers.addAll(accountToUsersMap.get(c.AccountId));
        }
        
        for (Id uId : caseUsers) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'Support ticket submitted — confirmation',
                Body__c = 'Your support ticket "' + c.Subject + '" has been submitted successfully.',
                Priority__c = (c.Priority == 'High' || c.Priority == '3') ? 'High' : 'Medium',
                Type__c = 'Case',
                Target_Record_Id__c = c.Id,
                Is_Read__c = false
            ));
        }
    }
    
    for (Case c : casesToNotifyUpdate) {
        Set<Id> caseUsers = new Set<Id>();
        if (c.CreatedById != null) {
            caseUsers.add(c.CreatedById);
        }
        if (c.AccountId != null && accountToUsersMap.containsKey(c.AccountId)) {
            caseUsers.addAll(accountToUsersMap.get(c.AccountId));
        }
        
        for (Id uId : caseUsers) {
            newNotifs.add(new Portal_Notification__c(
                User__c = uId,
                Title__c = 'Ticket status update',
                Body__c = 'Support ticket "' + c.Subject + '" status has been updated to ' + c.Status + '.',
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