public without sharing class CMSContentController {

    @AuraEnabled
    public static Knowledge_kav__c saveArticle(Knowledge_kav__c article) {
        try {
            return CMSService.upsertArticle(article);
        } catch (Exception e) {
            throw new AuraHandledException('Error saving article: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void deleteArticle(Id articleId) {
        try {
            CMSService.deleteArticle(articleId);
        } catch (Exception e) {
            throw new AuraHandledException('Error deleting article: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static Knowledge_kav__c cloneArticle(Id articleId) {
        try {
            return CMSService.cloneArticle(articleId);
        } catch (Exception e) {
            throw new AuraHandledException('Error cloning article: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void reorderArticles(List<Id> orderedIds) {
        try {
            CMSService.reorderArticles(orderedIds);
        } catch (Exception e) {
            throw new AuraHandledException('Error reordering articles: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getPartnerUsers() {
        try {
            return [
                SELECT Id, Name, Username, Email 
                FROM User 
                WHERE IsActive = true 
                  AND UserType = 'PowerPartner'
                ORDER BY Name ASC
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching partner users: ' + e.getMessage());
        }
    }
}
