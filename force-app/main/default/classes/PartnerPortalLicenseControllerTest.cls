@isTest(SeeAllData=true)
public class PartnerPortalLicenseControllerTest {
    @isTest
    static void testLicensePortalOperations() {
        // Query or create an active Partner/Portal User
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        System.runAs(partnerUser) {
            Account endUserAcc = new Account(
                Name = 'License End User ' + DateTime.now().getTime(),
                ParentId = partnerUser.AccountId,
                aliasName__c = 'licu'
            );
            Database.DmlOptions dml = new Database.DmlOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            Database.insert(endUserAcc, dml);

            Server__c srv = new Server__c(
                Name = 'License Server',
                Account__c = endUserAcc.Id,
                MachineKey__c = 'lickey123',
                ServerEnvironment__c = '1',
                OperatingSystem__c = '10'
            );
            insert srv;

            // License expiring in 2 months (within standard renewal window)
            License__c lic = new License__c(
                Name = 'ASC-TEST-LIC',
                Server__c = srv.Id,
                DateExpires__c = DateTime.now().addMonths(2),
                Renewal_Opportunity_Window__c = 3
            );
            insert lic;

            License_Feature__c feat = new License_Feature__c(
                License__c = lic.Id,
                FeatureName__c = 'Feature A'
            );
            insert feat;

            Test.startTest();

            // 1. Test getDetailedRenewals
            PartnerPortalLicenseController.RenewalPageData pageData = PartnerPortalLicenseController.getDetailedRenewals();
            System.assertNotEquals(null, pageData, 'Should load renewals page data');

            // 2. Test createOpportunity
            PartnerPortalLicenseController.OpportunityResult oppResult = PartnerPortalLicenseController.createRenewalOpportunity(lic.Id);
            System.assertEquals(true, oppResult.success, 'Should successfully initiate opportunity creation');

            // Duplicate call should return existing opportunity
            PartnerPortalLicenseController.OpportunityResult dupOppResult = PartnerPortalLicenseController.createRenewalOpportunity(lic.Id);
            System.assertEquals(true, dupOppResult.success, 'Duplicate call should return success');

            // 3. Test createRenewalOpportunityAndCase
            PartnerPortalLicenseController.OpportunityCaseResult caseResult = PartnerPortalLicenseController.createRenewalOpportunityAndCase(lic.Id);
            System.assertEquals(true, caseResult.success, 'Should successfully initiate case creation');

            // Error cases
            PartnerPortalLicenseController.createRenewalOpportunity(null);
            PartnerPortalLicenseController.createRenewalOpportunityAndCase(null);
            PartnerPortalLicenseController.getUpcomingRenewals();
			PartnerPortalLicenseController.getLicenseHistory();
            Test.stopTest();
        }
    }
}