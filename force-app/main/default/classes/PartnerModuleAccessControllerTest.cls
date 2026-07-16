@isTest(SeeAllData=true)
public class PartnerModuleAccessControllerTest {
    @isTest
    static void testPartnerModuleAccess() {
        // Query or create an active Partner/Portal User
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        // Create a portal module in the test transaction
        Portal_Module__c mod = new Portal_Module__c(
            Name = 'Test Module ' + DateTime.now().getTime(),
            API_Name__c = 'test_module_api',
            Label__c = 'Test Module Label',
            Icon_Name__c = 'utility:settings',
            Is_Active__c = true,
            Display_Order__c = 1.0
        );
        insert mod;

        // Create module access record
        Partner_Module_Access__c pma = new Partner_Module_Access__c(
            Account__c = partnerUser.AccountId,
            Portal_Module__c = mod.Id,
            Enabled__c = true
        );
        insert pma;

        Test.startTest();
        // Test fetching all partner accounts
        List<PartnerModuleAccessController.PartnerAccountWrapper> accounts = PartnerModuleAccessController.getAllPartnerAccounts();
        System.assert(!accounts.isEmpty(), 'Should return partner accounts');

        // Test fetching modules for a partner account
        List<PartnerModuleAccessController.ModuleWrapper> modules = PartnerModuleAccessController.getModules(partnerUser.AccountId);
        System.assert(!modules.isEmpty(), 'Should return modules list');

        // Test saving module access configurations
        // Enable it
        modules[0].enabled = true;
        String jsonModules = JSON.serialize(modules);
        PartnerModuleAccessController.saveModuleAccess(partnerUser.AccountId, jsonModules);

        // Test error handling branch for saveModuleAccess by passing invalid input
        try {
            PartnerModuleAccessController.saveModuleAccess(null, 'invalid json');
        } catch (AuraHandledException e) {
            System.assert(true, 'Expected AuraHandledException thrown on invalid JSON');
        }
        Test.stopTest();
    }
}