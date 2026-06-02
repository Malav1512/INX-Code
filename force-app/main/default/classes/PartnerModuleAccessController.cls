public without sharing class PartnerModuleAccessController {

    // ─── Wrapper Classes ────────────────────────────────────────────────

    /**
     * @description Wrapper representing a portal module and its access state
     */
    public class ModuleWrapper {
        @AuraEnabled public Id moduleId;
        @AuraEnabled public String name;
        @AuraEnabled public String apiName;
        @AuraEnabled public String label;
        @AuraEnabled public String iconName;
        @AuraEnabled public Boolean enabled;
        @AuraEnabled public Id accessId;
    }

    /**
     * @description Wrapper for Partner Account table rows with enabled module count
     */
    public class PartnerAccountWrapper {
        @AuraEnabled public Id accountId;
        @AuraEnabled public String name;
        @AuraEnabled public String accountNumber;
        @AuraEnabled public String industry;
        @AuraEnabled public String accountType;
        @AuraEnabled public Integer enabledModuleCount;
        @AuraEnabled public Integer totalModuleCount;
    }

    // ─── Load All Partner Accounts ──────────────────────────────────────

    /**
     * @description Fetches all partner-enabled accounts with their enabled module counts
     * @return List of PartnerAccountWrapper with module access summary
     */
    @AuraEnabled(cacheable=false)
    public static List<PartnerAccountWrapper> getAllPartnerAccounts() {
        try {
            // 1. Get total active module count
            Integer totalModules = [
                SELECT COUNT() 
                FROM Portal_Module__c 
                WHERE Is_Active__c = true
            ];

            // 2. Get all partner accounts with active partner portal users
            Set<Id> partnerAccountIds = new Set<Id>();
            for (User u : [
                SELECT AccountId 
                FROM User 
                WHERE IsActive = true 
                  AND UserType = 'PowerPartner'
            ]) {
                if (u.AccountId != null) {
                    partnerAccountIds.add(u.AccountId);
                }
            }

            List<Account> accounts = [
                SELECT Id, Name, AccountNumber, Industry, Type
                FROM Account
                WHERE Id IN :partnerAccountIds
                ORDER BY Name ASC
            ];

            // 3. Get enabled module counts per account (bulk query)
            Set<Id> accountIds = new Set<Id>();
            for (Account acc : accounts) {
                accountIds.add(acc.Id);
            }

            Map<Id, Integer> enabledCountMap = new Map<Id, Integer>();
            for (AggregateResult ar : [
                SELECT Account__c accId, COUNT(Id) cnt
                FROM Partner_Module_Access__c
                WHERE Account__c IN :accountIds
                AND Enabled__c = true
                AND Portal_Module__r.Is_Active__c = true
                GROUP BY Account__c
            ]) {
                enabledCountMap.put((Id) ar.get('accId'), (Integer) ar.get('cnt'));
            }

            // 4. Build wrapper list
            List<PartnerAccountWrapper> results = new List<PartnerAccountWrapper>();
            for (Account acc : accounts) {
                PartnerAccountWrapper w = new PartnerAccountWrapper();
                w.accountId = acc.Id;
                w.name = acc.Name;
                w.accountNumber = acc.AccountNumber != null ? acc.AccountNumber : '—';
                w.industry = acc.Industry != null ? acc.Industry : '—';
                w.accountType = acc.Type != null ? acc.Type : '—';
                w.enabledModuleCount = enabledCountMap.containsKey(acc.Id) ? enabledCountMap.get(acc.Id) : 0;
                w.totalModuleCount = totalModules;
                results.add(w);
            }
            return results;
        } catch (Exception e) {
            throw new AuraHandledException('Error loading partners: ' + e.getMessage());
        }
    }

    // ─── Module Access Operations ───────────────────────────────────────

    /**
     * @description Fetches all active modules with access state for a given partner account
     * @param accountId The Partner Account Id
     * @return List of ModuleWrapper with enabled/disabled state
     */
    @AuraEnabled(cacheable=false)
    public static List<ModuleWrapper> getModules(Id accountId) {
        try {
            // 1. Fetch all active modules
            List<Portal_Module__c> allModules = [
                SELECT Id, Name, API_Name__c, Label__c, Icon_Name__c
                FROM Portal_Module__c 
                WHERE Is_Active__c = true 
                ORDER BY Display_Order__c ASC
            ];

            // 2. Fetch existing access records for this partner
            Map<Id, Partner_Module_Access__c> accessMap = new Map<Id, Partner_Module_Access__c>();
            for (Partner_Module_Access__c pma : [
                SELECT Id, Portal_Module__c, Enabled__c 
                FROM Partner_Module_Access__c 
                WHERE Account__c = :accountId
            ]) {
                accessMap.put(pma.Portal_Module__c, pma);
            }

            // 3. Construct wrapper list
            List<ModuleWrapper> results = new List<ModuleWrapper>();
            for (Portal_Module__c mod : allModules) {
                ModuleWrapper w = new ModuleWrapper();
                w.moduleId = mod.Id;
                w.name = mod.Name;
                w.apiName = mod.API_Name__c;
                w.label = mod.Label__c;
                w.iconName = mod.Icon_Name__c;
                w.enabled = accessMap.containsKey(mod.Id) ? accessMap.get(mod.Id).Enabled__c : false;
                w.accessId = accessMap.containsKey(mod.Id) ? accessMap.get(mod.Id).Id : null;
                results.add(w);
            }
            return results;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Persists module access configuration for a partner account (bulk-safe upsert)
     * @param accountId The Partner Account Id
     * @param jsonModules JSON string of List<ModuleWrapper>
     */
    @AuraEnabled
    public static void saveModuleAccess(Id accountId, String jsonModules) {
        try {
            List<ModuleWrapper> wrappers = (List<ModuleWrapper>) JSON.deserialize(jsonModules, List<ModuleWrapper>.class);
            List<Partner_Module_Access__c> toUpsert = new List<Partner_Module_Access__c>();

            for (ModuleWrapper w : wrappers) {
                toUpsert.add(new Partner_Module_Access__c(
                    Id = w.accessId,
                    Account__c = accountId,
                    Portal_Module__c = w.moduleId,
                    Enabled__c = w.enabled
                ));
            }

            if (!toUpsert.isEmpty()) {
                upsert toUpsert;
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error saving access: ' + e.getMessage());
        }
    }
}
