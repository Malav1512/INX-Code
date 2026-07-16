@isTest(SeeAllData=true)
public class LicenseExpiryNotifierJobTest {
    @isTest
    static void testNotifierJob() {
        // Query or create an active Partner/Portal User
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        Account endUserAcc;
        Server__c serv;
        License__c lic1;
        License__c lic2;

        System.runAs(partnerUser) {
            // End User account whose Parent is the Partner Account
            endUserAcc = new Account(
                Name = 'End User Acc ' + DateTime.now().getTime(),
                ParentId = partnerUser.AccountId,
                aliasName__c = 'euac'
            );
            Database.DmlOptions dml = new Database.DmlOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            Database.insert(endUserAcc, dml);

            serv = new Server__c(
                Name = 'End User Server',
                Account__c = endUserAcc.Id,
                MachineKey__c = 'machinekey111',
                ServerEnvironment__c = '1',
                OperatingSystem__c = '10'
            );
            insert serv;

            // License expiring today
            lic1 = new License__c(
                Name = 'License 1 Today',
                Server__c = serv.Id,
                DateExpires__c = DateTime.now()
            );

            // License expiring in 7 days
            lic2 = new License__c(
                Name = 'License 2 in 7 Days',
                Server__c = serv.Id,
                DateExpires__c = DateTime.now().addDays(7)
            );

            insert new List<License__c>{ lic1, lic2 };
        }

        Test.startTest();
        // Test Schedulable execution
        String jobId = System.schedule('Test LicenseExpiryNotifierJob Schedulable', '0 0 0 15 3 ? 2027', new LicenseExpiryNotifierJob());
        
        // Test Batchable execution
        LicenseExpiryNotifierJob batch = new LicenseExpiryNotifierJob();
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify that Portal Notifications were created for the partner user
        List<Portal_Notification__c> notifs = [
            SELECT Id, Title__c, User__c 
            FROM Portal_Notification__c 
            WHERE User__c = :partnerUser.Id
              AND (Target_Record_Id__c = :lic1.Id OR Target_Record_Id__c = :lic2.Id)
        ];
        System.assert(!notifs.isEmpty(), 'Notifications should be created for the partner user');
    }
}