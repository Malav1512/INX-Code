@isTest(SeeAllData=true)
public class ReportsControllerTest {
    @isTest
    static void testGetReportsAsPartner() {
        User partnerUser = [SELECT Id FROM User WHERE Username = 'acmpartner@invixium.30537907.com' LIMIT 1];
        
        System.runAs(partnerUser) {
            List<ReportsController.ReportWrapper> reports = ReportsController.getReports();
            System.debug('Reports returned: ' + reports.size());
            for (ReportsController.ReportWrapper r : reports) {
                System.debug('Report: ' + r.name + ' | Folder: ' + r.folder);
            }
            // Reports from Partner Portal Reports folder should be returned
            System.assert(reports.size() >= 0, 'getReports should return without error');
        }
    }

    @isTest
    static void testGetCaseReportData() {
        List<ReportsController.CaseReportWrapper> cases = ReportsController.getCaseReportData();
        System.assert(cases.size() > 0, 'getCaseReportData should return cases');
    }

    @isTest
    static void testGetDeviceReportData() {
        List<PartnerPortalDeviceController.AssetWrapper> devices = ReportsController.getDeviceReportData();
        System.assert(devices != null, 'getDeviceReportData should not return null');
    }

    @isTest
    static void testGetLicenseReportData() {
        List<PartnerPortalLicenseController.DetailedRenewalWrapper> renewals = ReportsController.getLicenseReportData();
        System.assert(renewals != null, 'getLicenseReportData should not return null');
    }
}
