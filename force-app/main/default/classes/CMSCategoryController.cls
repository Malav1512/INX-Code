public without sharing class CMSCategoryController {

    @AuraEnabled
    public static Knowledge_Category__c saveCategory(Knowledge_Category__c category) {
        try {
            return CMSService.upsertCategory(category);
        } catch (Exception e) {
            throw new AuraHandledException('Error saving category: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void deleteCategory(Id categoryId) {
        try {
            CMSService.deleteCategory(categoryId);
        } catch (Exception e) {
            throw new AuraHandledException('Error deleting category: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void reorderCategories(List<Id> orderedIds) {
        try {
            CMSService.reorderCategories(orderedIds);
        } catch (Exception e) {
            throw new AuraHandledException('Error reordering categories: ' + e.getMessage());
        }
    }
}
