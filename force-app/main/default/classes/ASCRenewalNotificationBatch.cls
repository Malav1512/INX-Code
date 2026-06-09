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
        Date targetDate = Date.today().addMonths(monthsBeforeExpiry);
        return Database.getQueryLocator([
            SELECT Id, Name, DateExpires__c, CreatedById,
                   Server__r.Account__c, Server__r.Account__r.ParentId
            FROM License__c
            WHERE DateExpires__c = :targetDate
        ]);
    }

    public void execute(Database.BatchableContext bc, List<License__c> scope) {
        List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
        Set<Id> accountIds = new Set<Id>();
        
        for (License__c lic : scope) {
            if (lic.Server__r != null && lic.Server__r.Account__c != null) {
                accountIds.add(lic.Server__r.Account__c);
                if (lic.Server__r.Account__r.ParentId != null) {
                    accountIds.add(lic.Server__r.Account__r.ParentId);
                }
            }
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
        
        for (License__c lic : scope) {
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
            
            for (Id uId : usersToNotify) {
                String expDateStr = lic.DateExpires__c != null ? String.valueOf(lic.DateExpires__c).substring(0, 10) : '';
                newNotifs.add(new Portal_Notification__c(
                    User__c = uId,
                    Title__c = 'ASC Expiring Soon',
                    Body__c = 'Your ASC (License ' + lic.Name + ') is expiring in ' + monthsBeforeExpiry + ' months on ' + expDateStr + '.',
                    Priority__c = 'High',
                    Type__c = 'ASC',
                    Target_Record_Id__c = lic.Id,
                    Is_Read__c = false
                ));
            }
        }
        
        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }
    }

    public void finish(Database.BatchableContext bc) {
    }
}
