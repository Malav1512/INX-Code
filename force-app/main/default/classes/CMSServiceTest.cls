@isTest
public class CMSServiceTest {

    @isTest
    static void testModuleOperations() {
        // Test Create
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module',
            API_Name__c = 'Test_Module',
            Active__c = true,
            Sequence__c = 1
        );
        CMSService.upsertModule(mod);
        System.assertNotEquals(null, mod.Id, 'Module should be upserted');

        // Test Update
        mod.Subtitle__c = 'Updated Subtitle';
        CMSService.upsertModule(mod);

        // Test Reorder
        CMSService.reorderModules(new List<Id>{ mod.Id });

        // Test Delete (empty cascade)
        CMSService.deleteModule(mod.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Module__c WHERE Id = :mod.Id]);
    }

    @isTest
    static void testCategoryOperations() {
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module Cat',
            API_Name__c = 'Test_Module_Cat',
            Active__c = true
        );
        insert mod;

        // Test Create
        Knowledge_Category__c cat = new Knowledge_Category__c(
            Name = 'Test Category',
            Module__c = mod.Id,
            Active__c = true,
            Sequence__c = 1
        );
        CMSService.upsertCategory(cat);
        System.assertNotEquals(null, cat.Id, 'Category should be upserted');

        // Test Child Category
        Knowledge_Category__c childCat = new Knowledge_Category__c(
            Name = 'Child Category',
            Module__c = mod.Id,
            Parent_Category__c = cat.Id,
            Active__c = true
        );
        CMSService.upsertCategory(childCat);

        // Test Reorder
        CMSService.reorderCategories(new List<Id>{ cat.Id, childCat.Id });

        // Test Delete Category
        CMSService.deleteCategory(cat.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Category__c WHERE Id = :cat.Id]);
    }

    @isTest
    static void testArticleOperations() {
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module Art',
            API_Name__c = 'Test_Module_Art',
            Active__c = true
        );
        insert mod;

        Knowledge_Category__c cat = new Knowledge_Category__c(
            Name = 'Test Category Art',
            Module__c = mod.Id,
            Active__c = true
        );
        insert cat;

        // Test Create
        Knowledge_kav__c art = new Knowledge_kav__c(
            Title__c = 'Test Article',
            Module__c = mod.Id,
            Category__c = cat.Id,
            Published__c = true,
            Sort_Order__c = 1
        );
        CMSService.upsertArticle(art);
        System.assertNotEquals(null, art.Id, 'Article should be upserted');

        // Test Clone
        Knowledge_kav__c cloned = CMSService.cloneArticle(art.Id);
        System.assertNotEquals(null, cloned.Id, 'Article should be cloned');
        System.assert(cloned.Title__c.contains('Cloned'), 'Cloned title should contain prefix');

        // Test Reorder
        CMSService.reorderArticles(new List<Id>{ art.Id, cloned.Id });

        // Test Delete
        CMSService.deleteArticle(art.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_kav__c WHERE Id = :art.Id]);
    }

    @isTest
    static void testUpdateOperations() {
        // Test Create
        Knowledge_Update__c upd = new Knowledge_Update__c(
            Title__c = 'Test Update',
            Sequence__c = 1,
            Active__c = true
        );
        CMSService.upsertUpdate(upd);
        System.assertNotEquals(null, upd.Id, 'Update should be upserted');

        // Test Reorder
        CMSService.reorderUpdates(new List<Id>{ upd.Id });

        // Test Delete
        CMSService.deleteUpdate(upd.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Update__c WHERE Id = :upd.Id]);
    }
}