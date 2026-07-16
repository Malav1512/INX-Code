@isTest
public class CMSCategoryControllerTest {
    @isTest
    static void testController() {
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module Cat Controller', 
            API_Name__c = 'Test_Module_Cat_Controller', 
            Active__c = true
        );
        insert mod;

        Knowledge_Category__c cat = new Knowledge_Category__c(
            Name = 'Test Category Controller', 
            Module__c = mod.Id, 
            Active__c = true
        );
        
        Knowledge_Category__c savedCat = CMSCategoryController.saveCategory(cat);
        cat.Module__c = Userinfo.getUserId();
        try{CMSCategoryController.saveCategory(cat);}catch(Exception ex){}
        System.assertNotEquals(null, savedCat.Id, 'Should save category successfully');

        CMSCategoryController.reorderCategories(new List<Id>{ savedCat.Id });
        try{CMSCategoryController.reorderCategories(new List<Id>{ cat.Module__c });}catch(Exception ex){}
        CMSCategoryController.deleteCategory(savedCat.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Category__c WHERE Id = :savedCat.Id], 'Category should be deleted');
    }
}