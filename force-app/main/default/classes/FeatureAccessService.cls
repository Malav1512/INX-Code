/**
 * @description Enterprise Utility for validating Partner Feature Access
 * @author Antigravity
 */
public without sharing class FeatureAccessService {
    
    // Static cache to prevent redundant SOQL in the same transaction
    private static Map<String, Boolean> accessCache = new Map<String, Boolean>();
    private static Id currentAccountRef;

    /**
     * @description Validates if the current logged-in partner has access to a specific module
     * @param moduleApiName The unique API name of the portal module
     * @return Boolean
     */
    public static Boolean hasAccess(String moduleApiName) {
        if (String.isBlank(moduleApiName)) return false;
        
        // Return cached result if available
        if (accessCache.containsKey(moduleApiName)) {
            return accessCache.get(moduleApiName);
        }

        Id accountId = getPartnerAccountId();
        if (accountId == null) return false;

        // Query access record
        List<Partner_Module_Access__c> access = [
            SELECT Enabled__c 
            FROM Partner_Module_Access__c 
            WHERE Account__c = :accountId 
            AND Portal_Module__r.API_Name__c = :moduleApiName
            AND Portal_Module__r.Is_Active__c = true
            LIMIT 1
        ];

        Boolean isEnabled = !access.isEmpty() && access[0].Enabled__c;
        accessCache.put(moduleApiName, isEnabled);
        
        return isEnabled;
    }

    /**
     * @description Helper to get current User's AccountId (Partner User)
     */
    public static Id getPartnerAccountId() {
        if (currentAccountRef == null) {
            currentAccountRef = [SELECT AccountId FROM User WHERE Id = :UserInfo.getUserId()].AccountId;
        }
        return currentAccountRef;
    }

    /**
     * @description Enforces security by throwing an exception if access is denied
     */
    public static void validateAccess(String moduleApiName) {
        if (!hasAccess(moduleApiName)) {
            throw new AuraHandledException('Access Denied: You do not have permission to access the ' + moduleApiName + ' module.');
        }
    }

    /**
     * @description Retrieves the enabled modules mapping for the current user's contact/account
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Boolean> getEnabledModules() {
        Map<String, Boolean> moduleMap = new Map<String, Boolean>{
            'home' => true,
            'cases' => true,
            'devices' => true,
            'knowledge' => true,
            'reports' => true,
            'licenses' => true
        };

        if (UserInfo.getUserType() == 'Guest') {
            moduleMap.put('home', true);
            moduleMap.put('cases', false);
            moduleMap.put('devices', false);
            moduleMap.put('knowledge', true);
            moduleMap.put('reports', false);
            moduleMap.put('licenses', false);
            return moduleMap;
        }

        Id accountId = getPartnerAccountId();
        if (accountId == null) {
            // Internal Admin user testing, default all to true
            return moduleMap;
        }

        List<Partner_Module_Access__c> accessList = [
            SELECT Portal_Module__r.API_Name__c, Enabled__c
            FROM Partner_Module_Access__c
            WHERE Account__c = :accountId
            AND Portal_Module__r.Is_Active__c = true
        ];

        if (!accessList.isEmpty()) {
            moduleMap.put('home', false);
            moduleMap.put('cases', false);
            moduleMap.put('devices', false);
            moduleMap.put('knowledge', false);
            moduleMap.put('reports', false);
            moduleMap.put('licenses', false);

            for (Partner_Module_Access__c access : accessList) {
                String apiName = access.Portal_Module__r.API_Name__c;
                if (String.isBlank(apiName)) continue;
                
                String cleanApiName = apiName.toLowerCase();
                Boolean isEnabled = access.Enabled__c;

                if (cleanApiName == 'home') {
                    moduleMap.put('home', isEnabled);
                } else if (cleanApiName == 'cases') {
                    moduleMap.put('cases', isEnabled);
                } else if (cleanApiName == 'devices') {
                    moduleMap.put('devices', isEnabled);
                } else if (cleanApiName == 'knowledgebase' || cleanApiName == 'knowledge') {
                    moduleMap.put('knowledge', isEnabled);
                } else if (cleanApiName == 'reports') {
                    moduleMap.put('reports', isEnabled);
                } else if (cleanApiName == 'licenses') {
                    moduleMap.put('licenses', isEnabled);
                }
            }
        }

        return moduleMap;
    }
}