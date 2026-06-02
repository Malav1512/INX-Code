public without sharing class CMSUpdateController {

    @AuraEnabled
    public static Knowledge_Update__c saveUpdate(Knowledge_Update__c upd) {
        try {
            return CMSService.upsertUpdate(upd);
        } catch (Exception e) {
            throw new AuraHandledException('Error saving update: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void deleteUpdate(Id updateId) {
        try {
            CMSService.deleteUpdate(updateId);
        } catch (Exception e) {
            throw new AuraHandledException('Error deleting update: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void reorderUpdates(List<Id> orderedIds) {
        try {
            CMSService.reorderUpdates(orderedIds);
        } catch (Exception e) {
            throw new AuraHandledException('Error reordering updates: ' + e.getMessage());
        }
    }
}
