public without sharing class CMSService {

    // MODULE DML
    public static Knowledge_Module__c upsertModule(Knowledge_Module__c module) {
        checkObjectAccess('Knowledge_Module__c', new List<String>{'create', 'update'});
        upsert module;
        return module;
    }

    public static void deleteModule(Id moduleId) {
        checkObjectAccess('Knowledge_Module__c', new List<String>{'delete'});
        checkObjectAccess('Knowledge_Category__c', new List<String>{'delete'});
        checkObjectAccess('Knowledge_kav__c', new List<String>{'delete'});
        
        // Cascade delete child articles
        List<Knowledge_kav__c> articlesToDelete = [SELECT Id FROM Knowledge_kav__c WHERE Module__c = :moduleId];
        if (!articlesToDelete.isEmpty()) {
            delete articlesToDelete;
        }
        
        // Cascade delete child categories
        List<Knowledge_Category__c> categoriesToDelete = [SELECT Id FROM Knowledge_Category__c WHERE Module__c = :moduleId];
        if (!categoriesToDelete.isEmpty()) {
            delete categoriesToDelete;
        }
        
        // Delete module
        delete new Knowledge_Module__c(Id = moduleId);
    }

    public static void reorderModules(List<Id> orderedIds) {
        checkObjectAccess('Knowledge_Module__c', new List<String>{'update'});
        List<Knowledge_Module__c> modulesToUpdate = new List<Knowledge_Module__c>();
        for (Integer i = 0; i < orderedIds.size(); i++) {
            modulesToUpdate.add(new Knowledge_Module__c(
                Id = orderedIds[i],
                Sequence__c = i + 1
            ));
        }
        update modulesToUpdate;
    }

    // CATEGORY DML
    public static Knowledge_Category__c upsertCategory(Knowledge_Category__c category) {
        checkObjectAccess('Knowledge_Category__c', new List<String>{'create', 'update'});
        upsert category;
        return category;
    }

    public static void deleteCategory(Id categoryId) {
        checkObjectAccess('Knowledge_Category__c', new List<String>{'delete'});
        
        // 1. Clear Parent Category lookup on child categories to prevent delete block
        List<Knowledge_Category__c> childCategories = [SELECT Id FROM Knowledge_Category__c WHERE Parent_Category__c = :categoryId];
        if (!childCategories.isEmpty()) {
            for (Knowledge_Category__c cat : childCategories) {
                cat.Parent_Category__c = null;
            }
            update childCategories;
        }
        
        // 2. Clear Category lookup on articles to prevent delete block
        List<Knowledge_kav__c> articlesToUpdate = [SELECT Id FROM Knowledge_kav__c WHERE Category__c = :categoryId];
        if (!articlesToUpdate.isEmpty()) {
            for (Knowledge_kav__c art : articlesToUpdate) {
                art.Category__c = null;
            }
            update articlesToUpdate;
        }
        
        // 3. Delete category
        delete new Knowledge_Category__c(Id = categoryId);
    }

    public static void reorderCategories(List<Id> orderedIds) {
        checkObjectAccess('Knowledge_Category__c', new List<String>{'update'});
        List<Knowledge_Category__c> categoriesToUpdate = new List<Knowledge_Category__c>();
        for (Integer i = 0; i < orderedIds.size(); i++) {
            categoriesToUpdate.add(new Knowledge_Category__c(
                Id = orderedIds[i],
                Sequence__c = i + 1
            ));
        }
        update categoriesToUpdate;
    }

    // CONTENT (ARTICLE) DML
    public static Knowledge_kav__c upsertArticle(Knowledge_kav__c article) {
        checkObjectAccess('Knowledge_kav__c', new List<String>{'create', 'update'});
        upsert article;
        return article;
    }

    public static void deleteArticle(Id articleId) {
        checkObjectAccess('Knowledge_kav__c', new List<String>{'delete'});
        delete new Knowledge_kav__c(Id = articleId);
    }

    public static void reorderArticles(List<Id> orderedIds) {
        checkObjectAccess('Knowledge_kav__c', new List<String>{'update'});
        List<Knowledge_kav__c> articlesToUpdate = new List<Knowledge_kav__c>();
        for (Integer i = 0; i < orderedIds.size(); i++) {
            articlesToUpdate.add(new Knowledge_kav__c(
                Id = orderedIds[i],
                Sort_Order__c = i + 1
            ));
        }
        update articlesToUpdate;
    }

    public static Knowledge_kav__c cloneArticle(Id articleId) {
        checkObjectAccess('Knowledge_kav__c', new List<String>{'create'});
        
        // Dynamic query to get all fields
        Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Knowledge_kav__c.fields.getMap();
        Set<String> fieldsToQuery = new Set<String>{'Title__c'};
        for (String fieldName : fieldMap.keySet()) {
            Schema.DescribeFieldResult fieldDesc = fieldMap.get(fieldName).getDescribe();
            if (fieldDesc.isCreateable() && !fieldDesc.isCalculated() && fieldDesc.getName() != 'Id') {
                fieldsToQuery.add(fieldDesc.getName());
            }
        }
        List<String> fieldsList = new List<String>(fieldsToQuery);
        
        String query = 'SELECT ' + String.join(fieldsList, ', ') + ' FROM Knowledge_kav__c WHERE Id = :articleId LIMIT 1';
        Knowledge_kav__c original = Database.query(query);
        Knowledge_kav__c cloned = original.clone(false, true, false, false);
        
        cloned.Title__c = 'Cloned - ' + cloned.Title__c;
        cloned.Published__c = false; // Draft by default
        
        insert cloned;
        return cloned;
    }

    // UPDATE DML
    public static Knowledge_Update__c upsertUpdate(Knowledge_Update__c upd) {
        checkObjectAccess('Knowledge_Update__c', new List<String>{'create', 'update'});
        upsert upd;
        return upd;
    }

    public static void deleteUpdate(Id updateId) {
        checkObjectAccess('Knowledge_Update__c', new List<String>{'delete'});
        delete new Knowledge_Update__c(Id = updateId);
    }

    public static void reorderUpdates(List<Id> orderedIds) {
        checkObjectAccess('Knowledge_Update__c', new List<String>{'update'});
        List<Knowledge_Update__c> updatesToUpdate = new List<Knowledge_Update__c>();
        for (Integer i = 0; i < orderedIds.size(); i++) {
            updatesToUpdate.add(new Knowledge_Update__c(
                Id = orderedIds[i],
                Sequence__c = i + 1
            ));
        }
        update updatesToUpdate;
    }

    // Helper method to enforce CRUD
    private static void checkObjectAccess(String objectApiName, List<String> operations) {
        Schema.DescribeSObjectResult describe = Schema.getGlobalDescribe().get(objectApiName).getDescribe();
        for (String op : operations) {
            if (op == 'create' && !describe.isCreateable()) {
                throw new AuraHandledException('Insufficient Permissions: Cannot create ' + objectApiName);
            }
            if (op == 'update' && !describe.isUpdateable()) {
                throw new AuraHandledException('Insufficient Permissions: Cannot update ' + objectApiName);
            }
            if (op == 'delete' && !describe.isDeletable()) {
                throw new AuraHandledException('Insufficient Permissions: Cannot delete ' + objectApiName);
            }
            if (op == 'read' && !describe.isAccessible()) {
                throw new AuraHandledException('Insufficient Permissions: Cannot read ' + objectApiName);
            }
        }
    }
}
