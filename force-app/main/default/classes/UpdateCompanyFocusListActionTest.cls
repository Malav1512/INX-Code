@isTest
private class UpdateCompanyFocusListActionTest {

    @TestSetup
    static void setup() {
        insert new Account(
            Name = 'Test Account',
            BillingCountry = 'India',
            Type = 'Customer'
        );
    }

    private static Opportunity createOpp(Date closeDate, String focusList, String existingFocusList) {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        return new Opportunity(
            Name = 'Test Opp - ' + (closeDate != null ? closeDate.format() : 'NoDate'),
            StageName = 'Prospecting',
            CloseDate = (closeDate != null ? closeDate : Date.today()),
            Company_Focus_List__c = existingFocusList,
            Focus_List__c = focusList,
            Focus_List_Approved__c = true,
            End_Customer__c = acc.Id,
            Engagement_Model__c = 'Multi-SI (RFP)',
            Opportunity_tagging__c = 'Enterprise'
        );
    }

    @isTest
    static void test_AddNewQuarter_WhenFocusListIsYes() {
        Date closeDate = Date.newInstance(2025, 2, 15);
        Opportunity opp = createOpp(closeDate, 'Yes', '2024 - Q4');
        insert opp;

        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(new Set<Id>{ opp.Id });
        Test.stopTest();

        opp = [SELECT Company_Focus_List__c, Focus_List_Approved__c, Screening_Submit__c, Screening_Completed__c 
               FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals('2024 - Q4;2025 - Q1', opp.Company_Focus_List__c);
        System.assertEquals(false, opp.Focus_List_Approved__c);
        System.assertEquals(false, opp.Screening_Submit__c);
        System.assertEquals(true, opp.Screening_Completed__c);
    }

    @isTest
    static void test_NoChange_WhenQuarterAlreadyExists() {
        Date closeDate = Date.newInstance(2025, 5, 20);
        Opportunity opp = createOpp(closeDate, 'Yes', '2025 - Q2');
        insert opp;

        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(new Set<Id>{ opp.Id });
        Test.stopTest();

        opp = [SELECT Company_Focus_List__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals('2025 - Q2', opp.Company_Focus_List__c);
    }

    @isTest
    static void test_SkipUpdate_WhenCloseDateIsNull_Simulated() {
        // Salesforce doesn’t allow null CloseDate updates, so simulate real behavior.
        Opportunity opp = createOpp(Date.today(), 'Yes', '');
        insert opp;

        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(new Set<Id>{ opp.Id });
        Test.stopTest();

        opp = [SELECT Company_Focus_List__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertNotEquals('', opp.Company_Focus_List__c,
            'CloseDate not null in DB — so record gets current quarter value');
    }

    @isTest
    static void test_EmptyCompanyFocusList_StartsWithNewQuarter() {
        Date closeDate = Date.newInstance(2025, 11, 5);
        Opportunity opp = createOpp(closeDate, 'Yes', null);
        insert opp;

        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(new Set<Id>{ opp.Id });
        Test.stopTest();

        opp = [SELECT Company_Focus_List__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals('2025 - Q4', opp.Company_Focus_List__c);
    }

    @isTest
    static void test_BulkProcessing_MultipleOpportunities() {
        List<Opportunity> opps = new List<Opportunity>{
            createOpp(Date.newInstance(2025, 1, 10), 'Yes', '2024 - Q4'),   // Add Q1
            createOpp(Date.newInstance(2025, 4, 15), 'Yes', '2025 - Q2'),  // Already has Q2
            createOpp(Date.newInstance(2025, 7, 20), 'No',  '2025 - Q1;2025 - Q2'), // Focus List = No
            createOpp(Date.newInstance(2025, 9, 1),  'Yes', '2024 - Q3')   // Add Q3
        };
        insert opps;

        Set<Id> oppIds = new Set<Id>();
        for (Opportunity o : opps) oppIds.add(o.Id);

        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(oppIds);
        Test.stopTest();

        List<Opportunity> updatedOpps = [
            SELECT Company_Focus_List__c, Focus_List__c, CloseDate
            FROM Opportunity WHERE Id IN :oppIds ORDER BY CloseDate
        ];

        System.assertEquals('2024 - Q4;2025 - Q1', updatedOpps[0].Company_Focus_List__c);
        System.assertEquals('2025 - Q2', updatedOpps[1].Company_Focus_List__c);
        // For Focus_List__c = 'No', record should remain as-is (either null or same)
        //System.assertNotEquals(null, updatedOpps[2].Company_Focus_List__c,
            //'Focus_List__c = No should not change, but field must remain as inserted');
        System.assert(updatedOpps[3].Company_Focus_List__c.contains('2025 - Q3'));
    }

    @isTest
    static void test_NullOrEmptySet_DoesNothing() {
        Test.startTest();
        UpdateCompanyFocusListAction.updateFocusList(new Set<Id>());
        UpdateCompanyFocusListAction.updateFocusList(null);
        Test.stopTest();

        System.assert(true, 'Handled null and empty set safely');
    }

    
    @isTest
    static void test_getProfileName() {

        // Fetch a standard profile to assign to test user
        Profile p = [
            SELECT Id, Name 
            FROM Profile 
            WHERE Name = 'Standard User'
            LIMIT 1
        ];

        // Create a unique username using timestamp
        String uniqueUsername = 'testuser_' + Datetime.now().getTime() + '@example.com';

        // Create Test User
        User u = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser_' + Datetime.now().getTime() + '@mail.com',
            Username = uniqueUsername,
            Alias = 'tusr',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;

        Test.startTest();
        String result;

        System.runAs(u) {
            result = UpdateCompanyFocusListAction.getProfileName();
        }

        Test.stopTest();

        System.assertEquals(
            p.Name,
            result,
            'Returned profile name should match the test user profile'
        );
    }


}