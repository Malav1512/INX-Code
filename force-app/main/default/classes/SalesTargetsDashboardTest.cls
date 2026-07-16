@isTest
private class SalesTargetsDashboardTest {

    @TestSetup
    static void makeData() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User u = new User(
            FirstName = 'Test', LastName = 'Rep',
            Email = 'test.rep@example.com',
            Username = 'test.rep@example.com.sandbox',
            Alias = 'trep',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;

        insert new List<Sales_Target__c>{
            new Sales_Target__c(Sales_Reps__c = u.Id, Year__c = '2026', Quarter_1__c = 10000, Q1_Achievement__c = 9000,
                                Quarter_2__c = 11000, Q2_Achievement__c = 10000, Quarter_3__c = 12000, Q3_Achievement__c = 11000,
                                Quarter_4__c = 13000, Q4_Achievement__c = 12000),
            new Sales_Target__c(Sales_Reps__c = u.Id, Year__c = '2025', Quarter_1__c = 5000,  Q1_Achievement__c = 4000,
                                Quarter_2__c = 6000,  Q2_Achievement__c = 5000,  Quarter_3__c = 7000,  Q3_Achievement__c = 6000,
                                Quarter_4__c = 8000,  Q4_Achievement__c = 7000)
        };
    }

    @isTest
    static void testGetSalesTargets() {
        Test.startTest();
        List<Sales_Target__c> results = SalesTargetsDashboard.getSalesTargets();
        Test.stopTest();

        Assert.areEqual(1, results.size(), 'Should return only 2026 records');
        Assert.areEqual(10000, results[0].Quarter_1__c, 'Q1 Target should match');
    }
}