public class ASCRenewalNotificationBatch implements Database.Batchable<SObject>, Schedulable {
    
    // Configurable period in months (default 3 months)
    public Integer monthsBeforeExpiry = 3;

    public ASCRenewalNotificationBatch() {}

    public ASCRenewalNotificationBatch(Integer months) {
        this.monthsBeforeExpiry = months;
    }

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new ASCRenewalNotificationBatch(), 50);
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date maxFutureDate = Date.today().addMonths(24);
        return Database.getQueryLocator([
            SELECT Id, Name, DateExpires__c, CreatedById, Renewal_Opportunity_Window__c,
                   Server__r.Account__c, Server__r.Account__r.ParentId
            FROM License__c
            WHERE DateExpires__c >= TODAY AND DateExpires__c <= :maxFutureDate
        ]);
    }

    public void execute(Database.BatchableContext bc, List<License__c> scope) {
        Date today = Date.today();
        List<License__c> eligibleLicenses = new List<License__c>();
        
        for (License__c lic : scope) {
            if (lic.DateExpires__c != null) {
                Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null) 
                    ? Integer.valueOf(lic.Renewal_Opportunity_Window__c) 
                    : this.monthsBeforeExpiry;
                
                Date targetDate = today.addMonths(windowMonths);
                
                if (lic.DateExpires__c.date() == targetDate) {
                    eligibleLicenses.add(lic);
                }
            }
        }
        
        if (eligibleLicenses.isEmpty()) return;
        
        Set<Id> licenseIds = new Set<Id>();
        Set<Id> accountIds = new Set<Id>();
        
        for (License__c lic : eligibleLicenses) {
            licenseIds.add(lic.Id);
            if (lic.Server__r != null && lic.Server__r.Account__c != null) {
                accountIds.add(lic.Server__r.Account__c);
                if (lic.Server__r.Account__r.ParentId != null) {
                    accountIds.add(lic.Server__r.Account__r.ParentId);
                }
            }
        }
        
        Set<Id> licensesWithExpiryNotif = new Set<Id>();
        for (Portal_Notification__c notif : [
            SELECT Target_Record_Id__c FROM Portal_Notification__c 
            WHERE Target_Record_Id__c IN :licenseIds AND Type__c = 'ASC' AND Title__c = 'ASC Expiring Soon'
        ]) {
            licensesWithExpiryNotif.add(notif.Target_Record_Id__c);
        }
        
        Map<Id, Set<Id>> accountToUsersMap = new Map<Id, Set<Id>>();
        if (!accountIds.isEmpty()) {
            List<User> partnerUsers = [SELECT Id, AccountId FROM User WHERE AccountId IN :accountIds AND IsActive = true];
            for (User u : partnerUsers) {
                if (!accountToUsersMap.containsKey(u.AccountId)) {
                    accountToUsersMap.put(u.AccountId, new Set<Id>());
                }
                accountToUsersMap.get(u.AccountId).add(u.Id);
            }
        }
        
        List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
        
        for (License__c lic : eligibleLicenses) {
            if (licensesWithExpiryNotif.contains(lic.Id)) continue;
            
            Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null) 
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c) 
                : this.monthsBeforeExpiry;
                
            Set<Id> usersToNotify = new Set<Id>();
            if (lic.CreatedById != null) {
                usersToNotify.add(lic.CreatedById);
            }
            if (lic.Server__r != null && lic.Server__r.Account__c != null) {
                Id directAcc = lic.Server__r.Account__c;
                if (accountToUsersMap.containsKey(directAcc)) {
                    usersToNotify.addAll(accountToUsersMap.get(directAcc));
                }
                Id parentAcc = lic.Server__r.Account__r.ParentId;
                if (parentAcc != null && accountToUsersMap.containsKey(parentAcc)) {
                    usersToNotify.addAll(accountToUsersMap.get(parentAcc));
                }
            }
            
            String expDateStr = lic.DateExpires__c != null ? String.valueOf(lic.DateExpires__c).substring(0, 10) : '';
            for (Id uId : usersToNotify) {
                newNotifs.add(new Portal_Notification__c(
                    User__c = uId,
                    Title__c = 'ASC Expiring Soon',
                    Body__c = 'Your ASC (License ' + lic.Name + ') is expiring in ' + windowMonths + ' months on ' + expDateStr + '.',
                    Priority__c = 'High',
                    Type__c = 'ASC',
                    Target_Record_Id__c = lic.Id,
                    Is_Read__c = false
                ));
            }
            licensesWithExpiryNotif.add(lic.Id);
        }
        
        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }
    }

    public void finish(Database.BatchableContext bc) {
    }
}