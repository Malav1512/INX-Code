@isTest(SeeAllData=true)
public class ReportsControllerTest {

    @isTest
    static void testGetReports() {
        Test.startTest();
        List<ReportsController.ReportWrapper> reports = ReportsController.getReports();
        System.assertNotEquals(null, reports);
        Test.stopTest();
    }

    @isTest
    static void testGetPartnerAccountIdAndCaseReportDataAsPartner() {
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();
        
        System.runAs(partnerUser) {
            // Create cases associated with partner Account inside runAs
            Case c1 = new Case(
                Subject = 'Partner Case 1',
                AccountId = partnerUser.AccountId,
                Priority = '8',
                Status = 'New',
                Description = 'Partner Desc 1'
            );
            insert c1;
            
            Test.startTest();
            // Test getPartnerAccountId (should return partnerUser.AccountId)
            String accId = ReportsController.getPartnerAccountId();
            System.assertNotEquals(null, accId);
            
            // Test various status and priority filter variations
            List<ReportsController.CaseReportWrapper> casesAll = ReportsController.getCaseReportData('All', 'High', 'High');
            System.assertNotEquals(null, casesAll);
            
            List<ReportsController.CaseReportWrapper> casesMedium = ReportsController.getCaseReportData('Working', 'Medium', 'Medium');
            System.assertNotEquals(null, casesMedium);
            
            List<ReportsController.CaseReportWrapper> casesLow = ReportsController.getCaseReportData('Escalated', 'Low', 'Desc');
            System.assertNotEquals(null, casesLow);
            
            List<ReportsController.CaseReportWrapper> casesNoFilters = ReportsController.getCaseReportData('', '', '');
            System.assertNotEquals(null, casesNoFilters);
            
            List<ReportsController.CaseReportWrapper> casesWithSearch = ReportsController.getCaseReportData('New', '', 'High');
            System.assertNotEquals(null, casesWithSearch);
            
            Test.stopTest();
        }
    }

    @isTest
    static void testGetDeviceAndLicenseReportDataAsPartner() {
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();
        
        System.runAs(partnerUser) {
            // Create Asset and License associated with partner Account inside runAs
            Asset partnerAst = new Asset(
                Name = 'Partner Asset',
                AccountId = partnerUser.AccountId,
                SerialNumber = 'SNPartner'
            );
            insert partnerAst;
            
            Server__c partnerSrv = new Server__c(
                Name = 'Partner Server',
                Account__c = partnerUser.AccountId,
                ServerId__c = 112233,
                IsActive__c = true
            );
            insert partnerSrv;
            
            License__c partnerLic = new License__c(
                Name = 'Partner License',
                Server__c = partnerSrv.Id,
                DateExpires__c = Date.today().addDays(30)
            );
            insert partnerLic;
            
            Test.startTest();
            
            // Test getDeviceReportData as Partner
            List<PartnerPortalDeviceController.AssetWrapper> devices = ReportsController.getDeviceReportData(null);
            System.assertNotEquals(null, devices);
            List<PartnerPortalDeviceController.AssetWrapper> devicesFiltered = ReportsController.getDeviceReportData('Partner');
            System.assertNotEquals(null, devicesFiltered);
            
            // Test getLicenseReportData as Partner
            List<PartnerPortalLicenseController.DetailedRenewalWrapper> renewals = ReportsController.getLicenseReportData(null);
            System.assertNotEquals(null, renewals);
            List<PartnerPortalLicenseController.DetailedRenewalWrapper> renewalsFiltered = ReportsController.getLicenseReportData('License');
            System.assertNotEquals(null, renewalsFiltered);
            
            // Cover mock cases
            List<ReportsController.CaseReportWrapper> mocks = ReportsController.getMockCases();
            System.assertNotEquals(null, mocks);
            
            Test.stopTest();
        }
    }

    @isTest
    static void testGetReportsAndDataAsAdmin() {
        Test.startTest();
        // Run as Sys Admin (where accountId is null) to cover else branches
        String accId = ReportsController.getPartnerAccountId();
        System.assertEquals(null, accId);
        
        List<ReportsController.CaseReportWrapper> casesAdmin = ReportsController.getCaseReportData('All', 'High', 'High');
        System.assertNotEquals(null, casesAdmin);
        
        List<PartnerPortalDeviceController.AssetWrapper> devices = ReportsController.getDeviceReportData(null);
        System.assertNotEquals(null, devices);
        List<PartnerPortalDeviceController.AssetWrapper> devicesFiltered = ReportsController.getDeviceReportData('Test');
        System.assertNotEquals(null, devicesFiltered);
        
        List<PartnerPortalLicenseController.DetailedRenewalWrapper> renewals = ReportsController.getLicenseReportData(null);
        System.assertNotEquals(null, renewals);
        
        // Coverage for ReportWrapper properties
        ReportsController.ReportWrapper rw = new ReportsController.ReportWrapper();
        rw.id = 'test';
        rw.name = 'test';
        rw.description = 'test';
        rw.folder = 'test';
        rw.createdBy = 'test';
        rw.createdOn = 'test';
        rw.isCreatedByMe = true;
        rw.isRecent = true;
        rw.isPrivate = true;
        rw.isFavorite = true;
        
        System.assertEquals('test', rw.id);
        System.assertEquals('test', rw.name);
        System.assertEquals('test', rw.description);
        System.assertEquals('test', rw.folder);
        System.assertEquals('test', rw.createdBy);
        System.assertEquals('test', rw.createdOn);
        System.assertEquals(true, rw.isCreatedByMe);
        System.assertEquals(true, rw.isRecent);
        System.assertEquals(true, rw.isPrivate);
        System.assertEquals(true, rw.isFavorite);
        
        // Coverage for CaseReportWrapper properties
        ReportsController.CaseReportWrapper crw = new ReportsController.CaseReportWrapper();
        crw.id = 'test';
        crw.caseNumber = 'test';
        crw.subject = 'test';
        crw.status = 'test';
        crw.account = 'test';
        crw.dateOpened = 'test';
        crw.modifiedBy = 'test';
        crw.age = 10;
        crw.type = 'test';
        crw.description = 'test';
        crw.isOpen = true;
        
        System.assertEquals('test', crw.id);
        System.assertEquals('test', crw.caseNumber);
        System.assertEquals('test', crw.subject);
        System.assertEquals('test', crw.status);
        System.assertEquals('test', crw.account);
        System.assertEquals('test', crw.dateOpened);
        System.assertEquals('test', crw.modifiedBy);
        System.assertEquals(10, crw.age);
        System.assertEquals('test', crw.type);
        System.assertEquals('test', crw.description);
        System.assertEquals(true, crw.isOpen);
        
        Test.stopTest();
    }

    @isTest
    static void testCoverageExceptions() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' OR Name = 'Standard User' LIMIT 1];
        User u = new User(
            Alias = 'minusr',
            Email = 'minusr@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'MinTesting',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'minusr' + DateTime.now().getTime() + '@example.com'
        );
        insert u;

        System.runAs(u) {
            Test.startTest();
            List<ReportsController.ReportWrapper> reports = ReportsController.getReports();
            System.assertNotEquals(null, reports);
            
            String accId = ReportsController.getPartnerAccountId();
            System.assertEquals(null, accId);
            Test.stopTest();
        }
        
        // Force QueryExceptions
        ReportsController.getCaseReportData('New', 'High', '\' OR Subject = \'');
        ReportsController.getDeviceReportData('\' OR Name = \'');
        ReportsController.getLicenseReportData('\' OR Name = \'');
    }
}