@IsTest
private class CustomerMilestoneTimeCalculatorTest {

    @testSetup
    static void createData() {

        Account acc = new Account(
            Name = 'Test Account',
            BillingCountry = 'India'
        );
        insert acc;

        Case cs = new Case(
            Subject = 'Test Case',
            Status = 'New',
            Origin = 'Phone',
            Priority = '1',
            AccountId = acc.Id
        );
        insert cs;
    }

    @IsTest
    static void testCalculateMilestoneTriggerTime() {

        Case cs = [
            SELECT Id
            FROM Case
            LIMIT 1
        ];

        // Get any existing Milestone Type
        MilestoneType mt = [
            SELECT Id, Name
            FROM MilestoneType
            LIMIT 1
        ];

        Test.startTest();

        CustomerMilestoneTimeCalculator calc =
            new CustomerMilestoneTimeCalculator();

        Integer minutes =
            calc.calculateMilestoneTriggerTime(cs.Id, mt.Id);

        Test.stopTest();

        System.assertNotEquals(
            null,
            minutes,
            'Returned minutes should not be null.'
        );

        System.assert(
            minutes >= 0,
            'Milestone time should be zero or greater.'
        );
    }

    @IsTest
    static void testMediumPriority() {

        Account acc = new Account(
            Name='Medium Account',
            BillingCountry='India'
        );
        insert acc;

        Case cs = new Case(
            Subject='Medium',
            Status='New',
            Origin='Phone',
            Priority='5',
            AccountId=acc.Id
        );
        insert cs;

        MilestoneType mt = [
            SELECT Id
            FROM MilestoneType
            LIMIT 1
        ];

        Test.startTest();

        Integer result = new CustomerMilestoneTimeCalculator()
            .calculateMilestoneTriggerTime(cs.Id, mt.Id);

        Test.stopTest();

        System.assert(result >= 0);
    }

    @IsTest
    static void testHighPriority() {

        Account acc = new Account(
            Name='High Account',
            BillingCountry='India'
        );
        insert acc;

        Case cs = new Case(
            Subject='High',
            Status='New',
            Origin='Phone',
            Priority='8',
            AccountId=acc.Id
        );
        insert cs;

        MilestoneType mt = [
            SELECT Id
            FROM MilestoneType
            LIMIT 1
        ];

        Test.startTest();

        Integer result = new CustomerMilestoneTimeCalculator()
            .calculateMilestoneTriggerTime(cs.Id, mt.Id);

        Test.stopTest();

        System.assert(result >= 0);
    }
}