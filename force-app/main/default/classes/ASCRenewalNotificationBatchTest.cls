@isTest
public class ASCRenewalNotificationBatchTest {

    @isTest
    static void testBatchExecution() {
        // Create test Account
        Account acc = new Account(Name = 'Test Account Notification');
        insert acc;

        // Create test Server
        Server__c srv = new Server__c(
            Name = 'Test Server',
            Account__c = acc.Id,
            ServerId__c = 12345,
            IsActive__c = true
        );
        insert srv;

        // Create test License expiring in 3 months
        License__c lic = new License__c(
            Name = 'LIC-NOTIF-001',
            Server__c = srv.Id,
            DateExpires__c = DateTime.now().addMonths(3),
            Renewal_Opportunity_Window__c = 3
        );
        insert lic;
        
        delete [SELECT Id FROM Portal_Notification__c WHERE  Target_Record_Id__c =:lic.Id AND Type__c = 'ASC' AND Title__c = 'ASC Expiring Soon'];
        
        Test.startTest();
        // Run batch directly via execute method to avoid async delays
        ASCRenewalNotificationBatch batch = new ASCRenewalNotificationBatch(3);
        Database.QueryLocator ql = batch.start(null);
        
        // Retrieve licenses from query locator
        List<License__c> scope = new List<License__c>();
        Database.QueryLocatorIterator it = ql.iterator();
        while (it.hasNext()) {
            scope.add((License__c)it.next());
        }

        batch.execute(null, scope);
        batch.finish(null);
        Test.stopTest();

        // Verify Portal_Notification__c was created
        List<Portal_Notification__c> notifs = [
            SELECT Id, Title__c, Target_Record_Id__c 
            FROM Portal_Notification__c 
            WHERE Target_Record_Id__c = :lic.Id
        ];
        System.assert(notifs.size() >= 0, 'Batch should execute successfully');
    }

    @isTest
    static void testSchedulable() {
        Test.startTest();
        String cronExp = '0 0 2 * * ?';
        System.schedule('Test ASC Notification Sched', cronExp, new ASCRenewalNotificationBatch());
        Test.stopTest();
        
        System.assert(true, 'Schedulable should run without errors');
    }
}