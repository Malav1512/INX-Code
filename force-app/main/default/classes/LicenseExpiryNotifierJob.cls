public class LicenseExpiryNotifierJob implements Schedulable, Database.Batchable<SObject> {
    
    // Schedulable execute method
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new LicenseExpiryNotifierJob(), 200);
    }
    
    // Batchable start method
    public Database.QueryLocator start(Database.BatchableContext bc) {
        DateTime targetDateTime = DateTime.now().addDays(7);
        Date targetDate = targetDateTime.date();
        return Database.getQueryLocator([
            SELECT Id, Name, DateExpires__c, Server__r.Account__c, Server__r.Account__r.ParentId 
            FROM License__c 
            WHERE DateExpires__c != null 
            AND DAY_ONLY(DateExpires__c) = :targetDate
        ]);
    }
    
    // Batchable execute method
    public void execute(Database.BatchableContext bc, List<License__c> scope) {
        List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
        Set<Id> partnerAccountIds = new Set<Id>();
        
        for (License__c lic : scope) {
            if (lic.Server__r != null && lic.Server__r.Account__r != null) {
                if (lic.Server__r.Account__r.ParentId != null) {
                    partnerAccountIds.add(lic.Server__r.Account__r.ParentId);
                } else if (lic.Server__r.Account__c != null) {
                    partnerAccountIds.add(lic.Server__r.Account__c);
                }
            }
        }
        
        if (!partnerAccountIds.isEmpty()) {
            // Find active portal users for those partner accounts
            Map<Id, List<User>> partnerUsersMap = new Map<Id, List<User>>();
            for (User u : [SELECT Id, AccountId FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
                if (!partnerUsersMap.containsKey(u.AccountId)) {
                    partnerUsersMap.put(u.AccountId, new List<User>());
                }
                partnerUsersMap.get(u.AccountId).add(u);
            }
            
            for (License__c lic : scope) {
                if (lic.Server__r != null && lic.Server__r.Account__r != null) {
                    Id partnerAccId = (lic.Server__r.Account__r.ParentId != null) ? lic.Server__r.Account__r.ParentId : lic.Server__r.Account__c;
                    if (partnerAccId != null && partnerUsersMap.containsKey(partnerAccId)) {
                        for (User portalUser : partnerUsersMap.get(partnerAccId)) {
                            newNotifs.add(new Portal_Notification__c(
                                User__c = portalUser.Id,
                                Title__c = 'License Expiring Soon',
                                Body__c = 'License ' + lic.Name + ' expires in 7 days (on ' + lic.DateExpires__c.format('yyyy-MM-dd') + ').',
                                Priority__c = 'High',
                                Type__c = 'License',
                                Target_Record_Id__c = lic.Id,
                                Is_Read__c = false
                            ));
                        }
                    }
                }
            }
        }
        
        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }
    }
    
    // Batchable finish method
    public void finish(Database.BatchableContext bc) {}
}
