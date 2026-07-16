@isTest
public class FeatureAccessServiceTest {

    @testSetup
    static void setupData() {
        // Assign a UserRole to current user if they don't have one to prevent portal user creation error
        User thisUser = [SELECT Id, UserRoleId FROM User WHERE Id = :UserInfo.getUserId()];
        if (thisUser.UserRoleId == null) {
            UserRole ur = [SELECT Id FROM UserRole WHERE PortalType = 'None' LIMIT 1];
            thisUser.UserRoleId = ur.Id;
            update thisUser;
        }

        System.runAs(thisUser) {
            // Create a test partner account
            Account testAcc = new Account(Name = 'Test Partner Account');
            insert testAcc;

            // Create contact associated with the account
            Contact testCon = new Contact(
                FirstName = 'Test',
                LastName = 'PartnerContact',
                AccountId = testAcc.Id,
                Email = 'testpartner@invixium.com'
            );
            insert testCon;

            // Query portal profile
            Profile p = [SELECT Id FROM Profile WHERE Id = :LMSTestHelper.getPartnerCommunityProfileId() LIMIT 1];

            User u = new User(
                Alias = 'tpart',
                Email = 'testpartner@invixium.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'PartnerContact',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = p.Id,
                ContactId = testCon.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'testpartner' + DateTime.now().getTime() + '@invixium.com'
            );
            insert u;

            // Create active modules
            List<Portal_Module__c> modules = new List<Portal_Module__c>{
                new Portal_Module__c(Name = 'Home', API_Name__c = 'home', Label__c = 'Home', Icon_Name__c = 'standard:home', Is_Active__c = true, Display_Order__c = 0),
                new Portal_Module__c(Name = 'Support Cases', API_Name__c = 'cases', Label__c = 'Cases', Icon_Name__c = 'standard:case', Is_Active__c = true, Display_Order__c = 1),
                new Portal_Module__c(Name = 'Device Management', API_Name__c = 'devices', Label__c = 'Devices', Icon_Name__c = 'standard:asset_relationship', Is_Active__c = true, Display_Order__c = 2),
                new Portal_Module__c(Name = 'Knowledge Base', API_Name__c = 'knowledgebase', Label__c = 'Knowledge Base', Icon_Name__c = 'standard:knowledge', Is_Active__c = true, Display_Order__c = 3),
                new Portal_Module__c(Name = 'Reports', API_Name__c = 'reports', Label__c = 'Reports', Icon_Name__c = 'standard:graph', Is_Active__c = true, Display_Order__c = 4),
                new Portal_Module__c(Name = 'License History', API_Name__c = 'licenses', Label__c = 'License History', Icon_Name__c = 'standard:contract', Is_Active__c = true, Display_Order__c = 5)
            };
            insert modules;
        }
    }

    @isTest
    static void testFeatureAccessServiceGuest() {
        Test.startTest();
        Map<String, Boolean> internalMap = FeatureAccessService.getEnabledModules();
        System.assertNotEquals(null, internalMap);
        System.assertEquals(true, internalMap.get('home'));
        Test.stopTest();
    }

    @isTest
    static void testFeatureAccessServicePartner() {
        User u = [SELECT Id, AccountId FROM User WHERE Alias = 'tpart' LIMIT 1];
        System.runAs(u) {
            Test.startTest();

            // Default with no explicit access records (all should be true by default)
            Map<String, Boolean> defaults = FeatureAccessService.getEnabledModules();
            System.assertEquals(true, defaults.get('home'));
            System.assertEquals(true, defaults.get('cases'));
            System.assertEquals(true, defaults.get('devices'));
            System.assertEquals(true, defaults.get('knowledge'));
            System.assertEquals(true, defaults.get('reports'));
            System.assertEquals(true, defaults.get('licenses'));

            Test.stopTest();
        }
    }

    @isTest
    static void testFeatureAccessServicePartnerWithAccessRecords() {
        User u = [SELECT Id, AccountId FROM User WHERE Alias = 'tpart' LIMIT 1];
        
        // Setup module access record for Home (enabled) and Cases (disabled)
        Portal_Module__c homeMod = [SELECT Id FROM Portal_Module__c WHERE API_Name__c = 'home' LIMIT 1];
        Portal_Module__c casesMod = [SELECT Id FROM Portal_Module__c WHERE API_Name__c = 'cases' LIMIT 1];
        
        List<Partner_Module_Access__c> accesses = new List<Partner_Module_Access__c>{
            new Partner_Module_Access__c(Account__c = u.AccountId, Portal_Module__c = homeMod.Id, Enabled__c = true),
            new Partner_Module_Access__c(Account__c = u.AccountId, Portal_Module__c = casesMod.Id, Enabled__c = false)
        };
        insert accesses;

        System.runAs(u) {
            Test.startTest();

            // With access records: cases and home have settings, rest are false (since accessList is not empty)
            Map<String, Boolean> modules = FeatureAccessService.getEnabledModules();
            System.assertEquals(true, modules.get('home'));
            System.assertEquals(false, modules.get('cases'));
            System.assertEquals(false, modules.get('devices')); // defaulted to false because configuration exists

            // Test hasAccess
            System.assertEquals(true, FeatureAccessService.hasAccess('home'));
            System.assertEquals(false, FeatureAccessService.hasAccess('cases'));
            System.assertEquals(false, FeatureAccessService.hasAccess('devices'));

            // Test validateAccess
            try {
                FeatureAccessService.validateAccess('home');
            } catch (Exception e) {
                System.assert(false, 'Should not throw exception for home');
            }

            try {
                FeatureAccessService.validateAccess('cases');
                System.assert(false, 'Should throw exception for cases');
            } catch (AuraHandledException e) {
                System.assert(true, 'AuraHandledException was successfully thrown');
            }

            Test.stopTest();
        }
    }

    @isTest
    static void testPartnerModuleAccessController() {
        // Query Account
        Account acc = [SELECT Id FROM Account WHERE Name = 'Test Partner Account' LIMIT 1];
        
        Test.startTest();
        
        // 1. Get all partner accounts
        List<PartnerModuleAccessController.PartnerAccountWrapper> partners = PartnerModuleAccessController.getAllPartnerAccounts();
        System.assertNotEquals(0, partners.size());
        
        // 2. Get modules for the account
        List<PartnerModuleAccessController.ModuleWrapper> modules = PartnerModuleAccessController.getModules(acc.Id);
        System.assertNotEquals(0, modules.size());
        
        // 3. Save module access configuration
        // Enable one and disable another
        for (PartnerModuleAccessController.ModuleWrapper wrapper : modules) {
            if (wrapper.apiName == 'home') {
                wrapper.enabled = true;
            } else if (wrapper.apiName == 'cases') {
                wrapper.enabled = false;
            }
        }
        
        PartnerModuleAccessController.saveModuleAccess(acc.Id, JSON.serialize(modules));
        
        // Verify saved configuration
        List<PartnerModuleAccessController.ModuleWrapper> modulesSaved = PartnerModuleAccessController.getModules(acc.Id);
        for (PartnerModuleAccessController.ModuleWrapper wrapper : modulesSaved) {
            if (wrapper.apiName == 'home') {
                System.assertEquals(true, wrapper.enabled);
            } else if (wrapper.apiName == 'cases') {
                System.assertEquals(false, wrapper.enabled);
            }
        }
        
        Test.stopTest();
    }
}