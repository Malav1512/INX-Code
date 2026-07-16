public without sharing class KnowledgeController {

    public class KnowledgeDataWrapper {
        @AuraEnabled public List<Knowledge_Module__c> modules {get;set;}
        @AuraEnabled public List<Knowledge_Category__c> categories {get;set;}
        @AuraEnabled public List<Knowledge_kav__c> articles {get;set;}
        @AuraEnabled public List<Knowledge_Update__c> updates {get;set;}
        
        public KnowledgeDataWrapper() {
            this.modules = new List<Knowledge_Module__c>();
            this.categories = new List<Knowledge_Category__c>();
            this.articles = new List<Knowledge_kav__c>();
            this.updates = new List<Knowledge_Update__c>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static KnowledgeDataWrapper getKnowledgeData() {
        // Enforce object-level security (CRUD) checks
        if (!Schema.sObjectType.Knowledge_Module__c.isAccessible() ||
            !Schema.sObjectType.Knowledge_Category__c.isAccessible() ||
            !Schema.sObjectType.Knowledge_kav__c.isAccessible() ||
            !Schema.sObjectType.Knowledge_Update__c.isAccessible()) {
            throw new AuraHandledException('Insufficient Permissions: The current user does not have Read access to the Knowledge custom objects (Knowledge_Module__c, Knowledge_Category__c, Knowledge_kav__c, Knowledge_Update__c). Please ensure the Guest User Profile has Read access to these objects.');
        }

        KnowledgeDataWrapper wrapper = new KnowledgeDataWrapper();
        try {
            // Get Current User's Profile Name or Role for visibility filtering
            Id userId = UserInfo.getUserId();
            User currentUser = [SELECT Profile.Name, UserRole.Name FROM User WHERE Id = :userId LIMIT 1];
            String profileName = currentUser.Profile != null ? currentUser.Profile.Name : '';
            String roleName = currentUser.UserRole != null ? currentUser.UserRole.Name : '';

            // Query active Knowledge Modules
            List<Knowledge_Module__c> rawModules = [
                SELECT Id, Name, API_Name__c, Subtitle__c, Description__c, Icon__c, Icon_Color__c, 
                       Sequence__c, Active__c, Visibility_Role__c, Layout_Type__c, Theme_Color__c
                FROM Knowledge_Module__c
                WHERE Active__c = true
                ORDER BY Sequence__c ASC, Name ASC
            ];
            
            // Filter modules by visibility role
            Set<Id> allowedModuleIds = new Set<Id>();
            for (Knowledge_Module__c mod : rawModules) {
                if (hasVisibility(mod.Visibility_Role__c, profileName, roleName, userId)) {
                    wrapper.modules.add(mod);
                    allowedModuleIds.add(mod.Id);
                }
            }

            // Query active Knowledge Categories lookup to allowed modules
            if (!allowedModuleIds.isEmpty()) {
                wrapper.categories = [
                    SELECT Id, Name, Module__c, Parent_Category__c, Sequence__c, Active__c, Description__c, Category_Type__c
                    FROM Knowledge_Category__c
                    WHERE Active__c = true AND Module__c IN :allowedModuleIds
                    ORDER BY Sequence__c ASC, Name ASC
                ];
            }

            // Query active published articles lookup to allowed modules
            if (!allowedModuleIds.isEmpty()) {
                List<Knowledge_kav__c> rawArticles = [
                    SELECT Id, Name, Title__c, Subtitle__c, Module__c, Category__c, Content__c, 
                           File_URL__c, Video_URL__c, Thumbnail_URL__c, External_Link__c, Version__c, 
                           Release_Date__c, File_Size__c, Tags__c, Sort_Order__c, Published__c, Featured__c, 
                           Item_Type__c, File_Type__c, Visibility_Role__c, Download_Label__c, Secondary_Action_Label__c, 
                           Secondary_Action_URL__c, Search_Keywords__c, LastModifiedDate, Is_Quick_Link__c, Icon__c,
                           Audience__c, Restricted_Users__c, Additional_Files__c
                    FROM Knowledge_kav__c
                    WHERE Module__c IN :allowedModuleIds
                      AND Published__c = true
                    ORDER BY Sort_Order__c ASC, Title__c ASC
                ];

                for (Knowledge_kav__c art : rawArticles) {
                    if (hasVisibility(art.Visibility_Role__c, profileName, roleName, userId) && checkAudienceVisibility(art, userId)) {
                        wrapper.articles.add(art);
                    }
                }
            }

            // Query active Knowledge Updates (excluding expired ones)
            wrapper.updates = [
                SELECT Id, Name, Title__c, Description__c, Link__c, Sequence__c, Active__c, Expiry_Date__c, Update_Type__c, CreatedDate
                FROM Knowledge_Update__c
                WHERE Active__c = true
                  AND (Expiry_Date__c = null OR Expiry_Date__c >= TODAY)
                ORDER BY Sequence__c ASC, CreatedDate DESC
                LIMIT 100
            ];

        } catch (Exception e) {
            throw new AuraHandledException('Error loading Knowledge Center data: ' + e.getMessage());
        }
        return wrapper;
    }

    @AuraEnabled(cacheable=true)
    public static List<Knowledge_kav__c> searchArticles(String searchTerm) {
        // Enforce object-level security (CRUD) checks
        if (!Schema.sObjectType.Knowledge_Module__c.isAccessible() ||
            !Schema.sObjectType.Knowledge_Category__c.isAccessible() ||
            !Schema.sObjectType.Knowledge_kav__c.isAccessible()) {
            throw new AuraHandledException('Insufficient Permissions: The current user does not have Read access to the Knowledge custom objects (Knowledge_Module__c, Knowledge_Category__c, Knowledge_kav__c). Please ensure the Guest User Profile has Read access to these objects.');
        }

        try {
            if (String.isBlank(searchTerm)) {
                return new List<Knowledge_kav__c>();
            }

            Id userId = UserInfo.getUserId();
            User currentUser = [SELECT Profile.Name, UserRole.Name FROM User WHERE Id = :userId LIMIT 1];
            String profileName = currentUser.Profile != null ? currentUser.Profile.Name : '';
            String roleName = currentUser.UserRole != null ? currentUser.UserRole.Name : '';

            String key = '%' + String.escapeSingleQuotes(searchTerm.trim()) + '%';
            List<Knowledge_kav__c> rawArticles = [
                SELECT Id, Name, Title__c, Subtitle__c, Module__c, Category__c, Content__c, 
                       File_URL__c, Video_URL__c, Thumbnail_URL__c, External_Link__c, Version__c, 
                       Release_Date__c, File_Size__c, Tags__c, Sort_Order__c, Published__c, Featured__c, 
                       Item_Type__c, File_Type__c, Visibility_Role__c, Download_Label__c, Secondary_Action_Label__c, 
                       Secondary_Action_URL__c, Search_Keywords__c, LastModifiedDate, Is_Quick_Link__c, Icon__c,
                       Module__r.Name, Category__r.Name, Audience__c, Restricted_Users__c, Additional_Files__c
                FROM Knowledge_kav__c
                WHERE Published__c = true
                  AND (Title__c LIKE :key 
                       OR Tags__c LIKE :key 
                       OR Module__r.Name LIKE :key
                       OR Category__r.Name LIKE :key)
                ORDER BY Sort_Order__c ASC, Title__c ASC
            ];

            List<Knowledge_kav__c> results = new List<Knowledge_kav__c>();
            for (Knowledge_kav__c art : rawArticles) {
                if (hasVisibility(art.Visibility_Role__c, profileName, roleName, userId) && checkAudienceVisibility(art, userId)) {
                    results.add(art);
                }
            }
            return results;
        } catch (Exception e) {
            throw new AuraHandledException('Error searching articles: ' + e.getMessage());
        }
    }

    private static Boolean hasVisibility(String visibilityRole, String profileName, String roleName, Id userId) {
        if (profileName != null && profileName.equalsIgnoreCase('System Administrator')) {
            return true;
        }

        if (String.isBlank(visibilityRole)) {
            return true; // Publicly visible if blank
        }
        
        List<String> roles = visibilityRole.split(',');
        String userIdStr = String.valueOf(userId);
        String userId15 = (userIdStr != null && userIdStr.length() >= 15) ? userIdStr.substring(0, 15) : '';
        
        for (String r : roles) {
            String trimmed = r.trim();
            if (trimmed.equalsIgnoreCase(profileName) || 
                trimmed.equalsIgnoreCase(roleName) || 
                trimmed.equalsIgnoreCase('All') || 
                trimmed.equalsIgnoreCase('Admin') && profileName != null && profileName.equalsIgnoreCase('System Administrator') ||
                (userIdStr != null && trimmed.equalsIgnoreCase(userIdStr)) || 
                (String.isNotBlank(userId15) && trimmed.equalsIgnoreCase(userId15))) {
                return true;
            }
        }
        return false;
    }

    private static Boolean checkAudienceVisibility(Knowledge_kav__c art, Id currentUserId) {
        String audience = art.Audience__c;
        if (String.isBlank(audience) || audience.equalsIgnoreCase('Guest')) {
            return true; // Guest user can view, meaning everyone can view
        }

        // If audience is Logged In, check if user is guest or restricted
        if (UserInfo.getUserType() == 'Guest') {
            return false; // Guest users cannot view 'Logged In' documents
        }

        // Check if current user is restricted
        String restricted = art.Restricted_Users__c;
        if (String.isNotBlank(restricted)) {
            String userIdStr = String.valueOf(currentUserId);
            String userId15 = userIdStr.substring(0, 15);
            List<String> restrictedIds = restricted.split(',');
            for (String rId : restrictedIds) {
                String trimmed = rId.trim();
                if (trimmed.equalsIgnoreCase(userIdStr) || trimmed.equalsIgnoreCase(userId15)) {
                    return false; // Excluded/Restricted user
                }
            }
        }

        return true; // Not restricted, logged in user can view
    }
}