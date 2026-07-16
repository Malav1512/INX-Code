@isTest
public class CMSModuleControllerTest {
    @isTest
    static void testModuleController() {
        Knowledge_Module__c mod = new Knowledge_Module__c(
            Name = 'Test Module Controller Class', 
            API_Name__c = 'Test_Module_Controller_Class', 
            Active__c = true,
            Sequence__c = 1
        );

        Knowledge_Module__c savedMod = CMSModuleController.saveModule(mod);
        System.assertNotEquals(null, savedMod.Id, 'Should save module successfully');

        // Verify workspace data fetch
        CMSModuleController.WorkspaceWrapper workspace = CMSModuleController.getWorkspaceData();
        System.assertNotEquals(null, workspace, 'Should fetch workspace data successfully');
        System.assert(workspace.modules.size() > 0, 'Workspace modules should contain our saved module');

        CMSModuleController.reorderModules(new List<Id>{ savedMod.Id });
        CMSModuleController.deleteModule(savedMod.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Module__c WHERE Id = :savedMod.Id], 'Module should be deleted');
    }
}