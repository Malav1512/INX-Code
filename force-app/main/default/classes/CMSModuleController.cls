public without sharing class CMSModuleController {

    public class WorkspaceWrapper {
        @AuraEnabled public List<Knowledge_Module__c> modules {get;set;}
        @AuraEnabled public List<Knowledge_Category__c> categories {get;set;}
        @AuraEnabled public List<Knowledge_kav__c> articles {get;set;}
        @AuraEnabled public List<Knowledge_Update__c> updates {get;set;}

        public WorkspaceWrapper() {
            this.modules = new List<Knowledge_Module__c>();
            this.categories = new List<Knowledge_Category__c>();
            this.articles = new List<Knowledge_kav__c>();
            this.updates = new List<Knowledge_Update__c>();
        }
    }

    @AuraEnabled
    public static WorkspaceWrapper getWorkspaceData() {
        WorkspaceWrapper wrapper = new WorkspaceWrapper();
        try {
            wrapper.modules = [
                SELECT Id, Name, API_Name__c, Subtitle__c, Description__c, Icon__c, Icon_Color__c, 
                       Sequence__c, Active__c, Visibility_Role__c, Layout_Type__c, Theme_Color__c
                FROM Knowledge_Module__c
                ORDER BY Sequence__c ASC, Name ASC
            ];

            wrapper.categories = [
                SELECT Id, Name, Module__c, Parent_Category__c, Sequence__c, Active__c, Description__c, Category_Type__c
                FROM Knowledge_Category__c
                ORDER BY Sequence__c ASC, Name ASC
            ];

            wrapper.articles = [
                SELECT Id, Name, Title__c, Subtitle__c, Module__c, Category__c, Content__c, 
                       File_URL__c, Video_URL__c, Thumbnail_URL__c, External_Link__c, Version__c, 
                       Release_Date__c, File_Size__c, Tags__c, Sort_Order__c, Published__c, Featured__c, 
                       Item_Type__c, File_Type__c, Visibility_Role__c, Download_Label__c, Secondary_Action_Label__c, 
                       Secondary_Action_URL__c, Search_Keywords__c, LastModifiedDate, Is_Quick_Link__c, Icon__c,
                       Audience__c, Restricted_Users__c, Additional_Files__c
                FROM Knowledge_kav__c
                ORDER BY Sort_Order__c ASC, Title__c ASC
            ];

            wrapper.updates = [
                SELECT Id, Name, Title__c, Description__c, Link__c, Sequence__c, Active__c, Expiry_Date__c, Update_Type__c, CreatedDate
                FROM Knowledge_Update__c
                ORDER BY Sequence__c ASC, CreatedDate DESC
            ];

        } catch (Exception e) {
            throw new AuraHandledException('Error fetching workspace data: ' + e.getMessage());
        }
        return wrapper;
    }

    @AuraEnabled
    public static Knowledge_Module__c saveModule(Knowledge_Module__c module) {
        try {
            return CMSService.upsertModule(module);
        } catch (Exception e) {
            throw new AuraHandledException('Error saving module: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void deleteModule(Id moduleId) {
        try {
            CMSService.deleteModule(moduleId);
        } catch (Exception e) {
            throw new AuraHandledException('Error deleting module: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void reorderModules(List<Id> orderedIds) {
        try {
            CMSService.reorderModules(orderedIds);
        } catch (Exception e) {
            throw new AuraHandledException('Error reordering modules: ' + e.getMessage());
        }
    }
}
