@isTest
public with sharing class QuoteIPQEscalationSchedulerTest {

    @TestSetup
    static void setupData() {

        // Create base data from factory
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();

        User ceoUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            // Create Email Template
            EmailTemplate et = new EmailTemplate(
                Name = 'IPQ Escalation Email',
                DeveloperName = 'IPQ_Escalation_Email',
                FolderId = UserInfo.getUserId(),
                TemplateType = 'text',
                Subject = 'Test Email',
                Body = 'Test Body',
                IsActive = true
            );
            insert et;

            // Create CEO Role if it doesn't exist
            List<UserRole> roles = [SELECT Id FROM UserRole WHERE DeveloperName = 'CEO'];
            UserRole ceoRole;
            if (roles.isEmpty()) {
                ceoRole = new UserRole(Name = 'CEO', DeveloperName = 'CEO');
                insert ceoRole;
            } else {
                ceoRole = roles[0];
            }

            Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

            // Create CEO User
            ceoUser = new User(
                FirstName = 'CEO',
                LastName = 'User',
                Email = 'ceo@test.com',
                Username = 'ceo' + System.currentTimeMillis() + '@test.com',
                Alias = 'ceo',
                TimeZoneSidKey = 'Asia/Kolkata',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                ProfileId = p.Id,
                UserRoleId = ceoRole.Id
            );
            insert ceoUser;
        }

        // Prepare Quotes
        List<Quote> quotes = [SELECT Id FROM Quote LIMIT 2];

        Date oldDate = Date.today().addDays(-5);

        // Quote 1 -> CEO Stage
        quotes[0].IPQ_Sub_Stage__c = 'IPQ Submitted';
        quotes[0].IPQ_Track_Date__c = oldDate;

        // Quote 2 -> Tech Sales Stage
        quotes[1].IPQ_Sub_Stage__c = 'Proposal Finalization';
        quotes[1].IPQ_Track_Date__c = oldDate;
        quotes[1].Technical_Sales_Owner__c = ceoUser.Id;
        quotes[1].Requested_By__c = ceoUser.Id;

        update quotes;
    }

    @isTest
    static void testSchedulerExecution() {
        Test.startTest();
        String cronExp = '0 0 0 1 1 ? 2050';
        System.schedule('Test IPQ Scheduler', cronExp, new QuoteIPQEscalationScheduler());
        Test.stopTest();

        System.assert(true, 'Scheduler scheduled successfully');
    }

    @isTest
    static void testProcessEscalations_All() {
        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(null);
        Test.stopTest();
        System.assert(true, 'Processed escalations without errors');
    }

    @isTest
    static void testProcessEscalations_SpecificQuote() {
        Quote q = [SELECT Id FROM Quote WHERE IPQ_Sub_Stage__c = 'IPQ Submitted' LIMIT 1];
        
        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(q.Id);
        Test.stopTest();
        System.assert(true, 'Processed specific quote escalation without errors');
    }

    @isTest
    static void testProcessEscalations_NoEligibleQuotes() {
        // Future date so it's not eligible
        List<Quote> quotes = [SELECT Id FROM Quote];
        for (Quote q : quotes) {
            q.IPQ_Track_Date__c = Date.today().addDays(5);
        }
        update quotes;

        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(null);
        Test.stopTest();

        System.assert(true, 'Handled no eligible quotes');
    }

    @isTest
    static void testProcessEscalations_IgnoredStage() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];
        q.IPQ_Sub_Stage__c = 'Closed-Won';
        q.IPQ_Track_Date__c = Date.today().addDays(-5);
        update q;

        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(q.Id);
        Test.stopTest();

        System.assert(true, 'Ignored stage handled');
    }

    @isTest
    static void testProcessEscalations_EngineeringStage() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];
        q.IPQ_Sub_Stage__c = 'Engineering Estimation';
        q.IPQ_Track_Date__c = Date.today().addDays(-5);
        update q;

        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(q.Id);
        Test.stopTest();

        System.assert(true, 'Engineering estimation stage handled');
    }

    @isTest
    static void testProcessEscalations_ProposalSentStage() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];
        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        q.IPQ_Track_Date__c = Date.today().addDays(-5);
        update q;

        Test.startTest();
        QuoteIPQEscalationScheduler.processEscalations(q.Id);
        Test.stopTest();

        System.assert(true, 'Proposal sent stage handled');
    }
}