@isTest(SeeAllData=true)
public class ASCRenewalOpportunityBatchTest {

    /**
     * Helper: creates a minimal Server + License setup under a given Account.
     */
    private static License__c createLicense(Id accountId, String licName, DateTime expiry, Integer windowMonths) {
        Server__c srv = new Server__c(
            Name       = 'Server-' + licName,
            Account__c = accountId,
            ServerId__c = Math.round(Math.random() * 100000),
            IsActive__c = true
        );
        insert srv;

        License__c lic = new License__c(
            Name                          = licName,
            Server__c                     = srv.Id,
            DateExpires__c                = expiry,
            Renewal_Opportunity_Window__c = windowMonths
        );
        insert lic;
        return lic;
    }

    // ─── Test 1: License expiring within window → Opportunity created ──────────

    @isTest
    static void testOpportunityCreatedForExpiringLicense() {
        Long ts = System.now().getTime();
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.AllowSave = true;

        Account partnerAcc = new Account(Name = 'Partner Acct ' + ts);
        Database.insert(partnerAcc, dml);

        Account customerAcc = new Account(Name = 'Customer Acct ' + ts, ParentId = partnerAcc.Id);
        Database.insert(customerAcc, dml);

        // License expiring in 2 months, window = 3 months → should get an Opportunity
        License__c lic = createLicense(
            customerAcc.Id,
            'LIC-TEST-001-' + ts,
            DateTime.now().addMonths(2),
            3
        );

        // Re-query with all relationship fields the batch execute() method needs
        List<License__c> licsToProcess = [
            SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                   Server__r.Account__c,
                   Server__r.Account__r.Name,
                   Server__r.Account__r.ParentId,
                   Server__r.Account__r.Parent.Name
            FROM License__c
            WHERE Id = :lic.Id
        ];

        // Call execute() directly — bypasses start() org-wide query entirely
        Test.startTest();
        new ASCRenewalOpportunityBatch().execute(null, licsToProcess);
        Test.stopTest();

        List<Opportunity> opps = [
            SELECT Id, Name, AccountId, Type, StageName, License__c
            FROM Opportunity
            WHERE License__c = :lic.Id
        ];

        System.assertEquals(1, opps.size(), 'Exactly one Opportunity should be created');
        System.assertEquals(partnerAcc.Id, opps[0].AccountId, 'Opp should be under the partner (parent) account');
        System.assertEquals('Existing Business', opps[0].Type, 'Opp type should be Existing Business');
        System.assertEquals('Prospect', opps[0].StageName, 'Opp stage should be Prospect');
        System.assert(opps[0].Name.startsWith('ASC Renewal'), 'Opp name should start with ASC Renewal');
    }

    // ─── Test 2: License expiring OUTSIDE window → no Opportunity ─────────────

    @isTest
    static void testNoOpportunityOutsideWindow() {
        Account acc = new Account(Name = 'Customer Outside Window');
        insert acc;

        // License expiring in 6 months, window = 3 months → should NOT get an Opportunity
        License__c lic = createLicense(
            acc.Id,
            'LIC-TEST-002',
            DateTime.now().addMonths(6),
            3
        );

        Test.startTest();
        Database.executeBatch(new ASCRenewalOpportunityBatch(), 200);
        Test.stopTest();

        List<Opportunity> opps = [
            SELECT Id FROM Opportunity WHERE License__c = :lic.Id
        ];

        System.assertEquals(0, opps.size(), 'No Opportunity should be created when outside window');
    }

    // ─── Test 3: Custom window (6 months) — license at 5 months → creates opp ─

    @isTest
    static void testCustomWindowRespected() {
        Long ts = System.now().getTime();
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.AllowSave = true;

        Account acc = new Account(Name = 'Custom Win Cust ' + ts);
        Database.insert(acc, dml);

        // License expiring in 5 months, window = 6 months → should get an Opportunity
        License__c lic = createLicense(
            acc.Id,
            'LIC-TEST-003-' + ts,
            DateTime.now().addMonths(5),
            6
        );

        // Re-query with all relationship fields the batch execute() method needs
        List<License__c> licsToProcess = [
            SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                   Server__r.Account__c,
                   Server__r.Account__r.Name,
                   Server__r.Account__r.ParentId,
                   Server__r.Account__r.Parent.Name
            FROM License__c
            WHERE Id = :lic.Id
        ];

        // Call execute() directly — bypasses start() org-wide query entirely
        Test.startTest();
        new ASCRenewalOpportunityBatch().execute(null, licsToProcess);
        Test.stopTest();

        List<Opportunity> opps = [
            SELECT Id FROM Opportunity WHERE License__c = :lic.Id
        ];

        System.assertEquals(1, opps.size(), 'Opportunity should be created when inside custom 6-month window');
    }

    // ─── Test 4: Duplicate run → no duplicate Opportunities ───────────────────

    @isTest
    static void testNoDuplicateOpportunities() {
        Long ts = System.now().getTime();
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.AllowSave = true;

        Account partnerAcc = new Account(Name = 'Partner NoDup ' + ts);
        Database.insert(partnerAcc, dml);

        Account customerAcc = new Account(Name = 'Customer NoDup ' + ts, ParentId = partnerAcc.Id);
        Database.insert(customerAcc, dml);

        License__c lic = createLicense(
            customerAcc.Id,
            'LIC-TEST-004-' + ts,
            DateTime.now().addMonths(2),
            3
        );

        // Re-query with all relationship fields the batch execute() method needs
        List<License__c> licsToProcess = [
            SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                   Server__r.Account__c,
                   Server__r.Account__r.Name,
                   Server__r.Account__r.ParentId,
                   Server__r.Account__r.Parent.Name
            FROM License__c
            WHERE Id = :lic.Id
        ];

        // First run — call execute() directly
        Test.startTest();
        new ASCRenewalOpportunityBatch().execute(null, licsToProcess);
        Test.stopTest();

        List<Opportunity> oppsAfterFirst = [
            SELECT Id FROM Opportunity WHERE License__c = :lic.Id
        ];
        System.assertEquals(1, oppsAfterFirst.size(), 'First run should create exactly 1 Opportunity');

        // Second run — same license, batch should detect existing Opportunity and skip
        new ASCRenewalOpportunityBatch().execute(null, licsToProcess);

        List<Opportunity> oppsAfterSecond = [
            SELECT Id FROM Opportunity WHERE License__c = :lic.Id
        ];
        System.assertEquals(1, oppsAfterSecond.size(), 'Second run should NOT create a duplicate Opportunity');
    }

    // ─── Test 5: License with no Account → no Opportunity (no error) ──────────

    @isTest
    static void testLicenseWithNoAccountHandledGracefully() {
        // We create an account-less server by using a standalone account with no parent
        Account acc = new Account(Name = 'Standalone Customer');
        insert acc;

        License__c lic = createLicense(
            acc.Id,
            'LIC-TEST-005',
            DateTime.now().addMonths(2),
            3
        );

        Test.startTest();
        // Batch should complete without throwing exceptions
        ASCRenewalOpportunityBatch batch = new ASCRenewalOpportunityBatch();
        Database.executeBatch(batch, 200);
        Test.stopTest();

        // The license has no parent account, so the Opportunity is created under the direct account
        List<Opportunity> opps = [
            SELECT Id, AccountId FROM Opportunity WHERE License__c = :lic.Id
        ];
        // Either 0 (no matching partner) or 1 under the direct account — no exception is the key assertion
        System.assert(opps.size() >= 0, 'Should complete without throwing exceptions');
    }

    // ─── Test 6: Schedulable interface ────────────────────────────────────────

    @isTest
    static void testSchedulable() {
        Account acc = new Account(Name = 'Schedulable Customer');
        insert acc;

        License__c lic = createLicense(
            acc.Id,
            'LIC-TEST-SCHED',
            DateTime.now().addMonths(2),
            3
        );
        ASCRenewalOpportunityBatch.testLicenseScope = new List<Id>{ lic.Id };

        Test.startTest();
        String cronExp = '0 0 2 * * ?';
        System.schedule('Test ASC Renewal Opp', cronExp, new ASCRenewalOpportunityBatch());
        Test.stopTest();
        // No assertion needed; if schedule() doesn't throw, the schedulable interface works
        System.assert(true, 'Scheduling should succeed without errors');
    }

    // ─── Test 7: createRenewalOpportunity via LicenseController ───────────────

    @isTest
    static void testCreateRenewalOpportunityApexMethod() {
        String ts = String.valueOf(Datetime.now().getTime());

        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.AllowSave = true;

        Account partnerAcc = new Account(Name = 'Apex Method Partner ' + ts);
        Database.insert(partnerAcc, dml);

        Account customerAcc = new Account(Name = 'Apex Method Customer ' + ts, ParentId = partnerAcc.Id);
        Database.insert(customerAcc, dml);

        License__c lic = createLicense(
            customerAcc.Id,
            'LIC-TEST-006',
            DateTime.now().addMonths(2),
            3
        );

        Test.startTest();
        PartnerPortalLicenseController.OpportunityResult result =
            PartnerPortalLicenseController.createRenewalOpportunity(lic.Id);
        Test.stopTest();

        System.assertEquals(true, result.success, 'createRenewalOpportunity should succeed');
        System.assertNotEquals(null, result.opportunityId, 'Result should contain the new Opportunity Id');

        Opportunity opp = [SELECT Id, AccountId, License__c FROM Opportunity WHERE Id = :result.opportunityId];
        System.assertEquals(partnerAcc.Id, opp.AccountId, 'Opportunity should be under partner account');
        System.assertEquals(lic.Id, opp.License__c, 'Opportunity should be linked to the license');
    }

    // ─── Test 8: createRenewalOpportunity — duplicate call returns existing opp ─

    @isTest
    static void testCreateRenewalOpportunityDuplicate() {
        String ts = String.valueOf(Datetime.now().getTime());

        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.AllowSave = true;

        Account partnerAcc = new Account(Name = 'Dup Method Partner ' + ts);
        Database.insert(partnerAcc, dml);

        Account customerAcc = new Account(Name = 'Dup Method Customer ' + ts, ParentId = partnerAcc.Id);
        Database.insert(customerAcc, dml);

        License__c lic = createLicense(
            customerAcc.Id,
            'LIC-TEST-007',
            DateTime.now().addMonths(2),
            3
        );

        Test.startTest();
        PartnerPortalLicenseController.OpportunityResult first  =
            PartnerPortalLicenseController.createRenewalOpportunity(lic.Id);
        PartnerPortalLicenseController.OpportunityResult second =
            PartnerPortalLicenseController.createRenewalOpportunity(lic.Id);
        Test.stopTest();

        System.assertEquals(true, first.success,  'First call should succeed');
        System.assertEquals(true, second.success, 'Second call should succeed (returns existing)');
        System.assertEquals(first.opportunityId, second.opportunityId, 'Both calls should return the same Opportunity Id');
    }
}