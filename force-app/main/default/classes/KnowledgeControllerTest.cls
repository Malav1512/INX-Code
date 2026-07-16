@isTest
public class KnowledgeControllerTest {
    @isTest
    static void testKnowledgeController() {
        // Create test Module
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Knowledge Module',
            API_Name__c = 'Test_Knowledge_Module',
            Active__c = true,
            Sequence__c = 1,
            Visibility_Role__c = 'All'
        );
        insert mod;

        // Create test Category
        Knowledge_Category__c cat = new Knowledge_Category__c(
            Name = 'Test Category Search',
            Module__c = mod.Id,
            Active__c = true,
            Sequence__c = 1
        );
        insert cat;

        // Create test Article (Guest/Public)
        Knowledge_kav__c art = new Knowledge_kav__c(
            Title__c = 'Test Article Title Spec',
            Module__c = mod.Id,
            Category__c = cat.Id,
            Published__c = true,
            Sort_Order__c = 1,
            Audience__c = 'Guest',
            Tags__c = 'Help,FAQ'
        );
        insert art;

        // Create restricted Article
        Knowledge_kav__c artRestricted = new Knowledge_kav__c(
            Title__c = 'Restricted Article',
            Module__c = mod.Id,
            Category__c = cat.Id,
            Published__c = true,
            Sort_Order__c = 2,
            Audience__c = 'Logged In',
            Restricted_Users__c = UserInfo.getUserId(),
            Visibility_Role__c = 'System Administrator'
        );
        insert artRestricted;

        // Create test Update
        Knowledge_Update__c upd = new Knowledge_Update__c(
            Title__c = 'Test Update Title',
            Active__c = true,
            Sequence__c = 1,
            Expiry_Date__c = Date.today().addDays(5)
        );
        insert upd;

        Test.startTest();
        // 1. Check knowledge data as Admin
        KnowledgeController.KnowledgeDataWrapper wrapper = KnowledgeController.getKnowledgeData();
        System.assertNotEquals(null, wrapper, 'Should return data wrapper');
        System.assert(wrapper.modules.size() > 0, 'Should contain at least one module');

        // 2. Search Articles
        List<Knowledge_kav__c> searchResults = KnowledgeController.searchArticles('Spec');
        System.assertNotEquals(null, searchResults, 'Should return search results');
        System.assert(searchResults.size() > 0, 'Should find the article containing Spec');
        
        List<Knowledge_kav__c> searchEmpty = KnowledgeController.searchArticles('');
        System.assertEquals(0, searchEmpty.size(), 'Empty search should return 0 results');
        Test.stopTest();
    }

    @isTest
    static void testVisibilityEdgeCases() {
        // Create Module with visibility rules
        Knowledge_Module__c mod2 = new Knowledge_Module__c(
            Name = 'Test Module Restricted',
            API_Name__c = 'Test_Module_Restricted',
            Active__c = true,
            Sequence__c = 2,
            Visibility_Role__c = 'RandomProfileName,' + UserInfo.getUserId()
        );
        insert mod2;

        Knowledge_Category__c cat2 = new Knowledge_Category__c(
            Name = 'Test Category 2',
            Module__c = mod2.Id,
            Active__c = true,
            Sequence__c = 1
        );
        insert cat2;

        Knowledge_kav__c art2 = new Knowledge_kav__c(
            Title__c = 'Restricted Spec Article',
            Module__c = mod2.Id,
            Category__c = cat2.Id,
            Published__c = true,
            Sort_Order__c = 1,
            Audience__c = 'Logged In',
            Visibility_Role__c = 'RandomRole,All'
        );
        insert art2;

        Test.startTest();
        // Running as same user (the UserId check in hasVisibility will succeed)
        KnowledgeController.KnowledgeDataWrapper wrapper = KnowledgeController.getKnowledgeData();
        System.assertNotEquals(null, wrapper);
        
        // Test search
        List<Knowledge_kav__c> searchResults = KnowledgeController.searchArticles('Restricted');
        System.assertNotEquals(null, searchResults);
        Test.stopTest();
    }
}