trigger LicenseTrigger on License__c (after insert, after update) {
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    Set<Id> serverIds = new Set<Id>();
    
    for (License__c l : Trigger.new) {
        if (l.Server__c != null) {
            serverIds.add(l.Server__c);
        }
    }
    
    Map<Id, Set<Id>> serverToUsersMap = new Map<Id, Set<Id>>();
    if (!serverIds.isEmpty()) {
        Map<Id, Server__c> srvMap = new Map<Id, Server__c>([
            SELECT Id, Account__c, Account__r.ParentId FROM Server__c WHERE Id IN :serverIds
        ]);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Server__c s : srvMap.values()) {
            if (s.Account__c != null) {
                partnerAccountIds.add(s.Account__c);
                if (s.Account__r.ParentId != null) {
                    partnerAccountIds.add(s.Account__r.ParentId);
                }
            }
        }
        
        List<User> partnerUsers = [SELECT Id, AccountId FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true];
        Map<Id, List<User>> accountToUsers = new Map<Id, List<User>>();
        for (User u : partnerUsers) {
            if (!accountToUsers.containsKey(u.AccountId)) {
                accountToUsers.put(u.AccountId, new List<User>());
            }
            accountToUsers.get(u.AccountId).add(u);
        }
        
        for (Server__c s : srvMap.values()) {
            Set<Id> uIds = new Set<Id>();
            if (s.Account__c != null) {
                if (accountToUsers.containsKey(s.Account__c)) {
                    for(User u: accountToUsers.get(s.Account__c)) uIds.add(u.Id);
                }
                if (s.Account__r.ParentId != null && accountToUsers.containsKey(s.Account__r.ParentId)) {
                    for(User u: accountToUsers.get(s.Account__r.ParentId)) uIds.add(u.Id);
                }
            }
            serverToUsersMap.put(s.Id, uIds);
        }
    }
    
    Set<Id> licenseIds = new Set<Id>();
    for (License__c l : Trigger.new) {
        licenseIds.add(l.Id);
    }
    
    Set<Id> licensesWithExpiryNotif = new Set<Id>();
    for (Portal_Notification__c notif : [
        SELECT Target_Record_Id__c FROM Portal_Notification__c 
        WHERE Target_Record_Id__c IN :licenseIds AND Type__c = 'ASC' AND Title__c = 'ASC Expiring Soon'
    ]) {
        licensesWithExpiryNotif.add(notif.Target_Record_Id__c);
    }
    
    for (License__c l : Trigger.new) {
        Set<Id> specificUsers = new Set<Id>();
        if (l.CreatedById != null) {
            specificUsers.add(l.CreatedById);
        }
        if (l.Server__c != null && serverToUsersMap.containsKey(l.Server__c)) {
            specificUsers.addAll(serverToUsersMap.get(l.Server__c));
        }
        
        if (Trigger.isInsert) {
            for (Id uId : specificUsers) {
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
        
        if (l.DateExpires__c != null) {
            Integer windowMonths = (l.Renewal_Opportunity_Window__c != null) ? Integer.valueOf(l.Renewal_Opportunity_Window__c) : 3;
            Date windowCutoff = Date.today().addMonths(windowMonths);
            Date expiryDate = l.DateExpires__c.date();
            
            if (expiryDate <= windowCutoff && expiryDate >= Date.today() && !licensesWithExpiryNotif.contains(l.Id)) {
                String expDateStr = String.valueOf(l.DateExpires__c).substring(0, 10);
                for (Id uId : specificUsers) {
                    newNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'ASC Expiring Soon',
                        Body__c = 'Your ASC (License ' + l.Name + ') is expiring in ' + windowMonths + ' months on ' + expDateStr + '.',
                        Priority__c = 'High',
                        Type__c = 'ASC',
                        Target_Record_Id__c = l.Id,
                        Is_Read__c = false
                    ));
                }
                licensesWithExpiryNotif.add(l.Id);
            }
        }
    }
    
    if (!newNotifs.isEmpty()) {
        insert newNotifs;
    }
}