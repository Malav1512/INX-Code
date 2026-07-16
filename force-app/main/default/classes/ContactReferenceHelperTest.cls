/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-29-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class ContactReferenceHelperTest {
    
    private static Id rlmPricebookId;
    private static Id nonRlmPricebookId;
    
    private static void setupCustomSettings() {
        // currentQuoteNumber__c custom setting
        List<currentQuoteNumber__c> qns = [SELECT Id FROM currentQuoteNumber__c LIMIT 1];
        if (qns.isEmpty()) {
            insert new currentQuoteNumber__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                currentQuoteNumber__c = 1000,
                currentQuoteNumberIndia__c = 1000
            );
        }

        // DeskComMigrationSetting__c custom setting
        List<DeskComMigrationSetting__c> migrationSettings = [SELECT Id FROM DeskComMigrationSetting__c LIMIT 1];
        if (migrationSettings.isEmpty()) {
            insert new DeskComMigrationSetting__c(
                isMigrationEnable__c = true
            );
        }

        // Custom Pricebooks satisfying RLM/Non-RLM validation rules
        Pricebook2 rlmPB = new Pricebook2(
            Name = 'Test RLM Pricebook',
            IsActive = true,
            RLM_Pricebook__c = true
        );
        Pricebook2 nonRlmPB = new Pricebook2(
            Name = 'Test Non-RLM Pricebook',
            IsActive = true,
            RLM_Pricebook__c = false
        );
        insert new List<Pricebook2>{rlmPB, nonRlmPB};
        rlmPricebookId = rlmPB.Id;
        nonRlmPricebookId = nonRlmPB.Id;

        // Create Product for Opportunity flow
        Product2 prod = new Product2(
            Name = 'IXM WEB SERVER LICENSE',
            IsActive = true
        );
        insert prod;
    }

    @isTest
    static void testActivateContacts_NullOrEmpty() {
        Test.startTest();
        // Passing null
        ContactReferenceHelper.activateContacts(null);
        // Passing empty set
        ContactReferenceHelper.activateContacts(new Set<Id>());
        Test.stopTest();
        
    }
    
    @isTest
    static void testActivateContacts_Success() {
        // Create test contacts
        Contact con1 = new Contact(
            LastName = 'TestInactive',
            Contact_Status__c = 'In Active'
        );
        Contact con2 = new Contact(
            LastName = 'TestActive',
            Contact_Status__c = 'Active'
        );
        insert new List<Contact>{con1, con2};
        
        Set<Id> contactIds = new Set<Id>{con1.Id, con2.Id};
        
        Test.startTest();
        ContactReferenceHelper.activateContacts(contactIds);
        Test.stopTest();
    }

    @isTest
    static void testActivateContacts_NoMatchingInactive() {
        // Create only active contacts
        Contact con1 = new Contact(
            LastName = 'TestActiveOnly',
            Contact_Status__c = 'Active'
        );
        insert con1;
        Set<Id> contactIds = new Set<Id>{con1.Id};
        
        Test.startTest();
        ContactReferenceHelper.activateContacts(contactIds);
        Test.stopTest();
    }

    @isTest
    static void testCaseTrigger_InsertAndUpdate() {
        setupCustomSettings();
        
        // 1. Create Inactive Contacts
        Contact con1 = new Contact(
            LastName = 'CaseTestContact1',
            Contact_Status__c = 'In Active'
        );
        Contact con2 = new Contact(
            LastName = 'CaseTestContact2',
            Contact_Status__c = 'In Active'
        );
        insert new List<Contact>{con1, con2};
        
        // 2. Insert Case with Contact1
        Case testCase = new Case(
            Subject = 'Test Case Status Activation',
            ContactId = con1.Id
        );
        
        Test.startTest();
        insert testCase;
        // 3. Update Case with Contact2
        testCase.ContactId = con2.Id;
        update testCase;
        Test.stopTest();
        
    }

    @isTest
    static void testQuoteTrigger_InsertAndUpdate() {
        setupCustomSettings();
        
        // 1. Create base data
        Account acc = new Account(Name = 'Test Quote Account', Price_Book_revenue__c = rlmPricebookId, Price_Book__c = nonRlmPricebookId);
        insert acc;
        
        Contact con1 = new Contact(
            LastName = 'QuoteTestContact1',
            Contact_Status__c = 'In Active',
            AccountId = acc.Id
        );
        Contact con2 = new Contact(
            LastName = 'QuoteTestContact2',
            Contact_Status__c = 'In Active',
            AccountId = acc.Id
        );
        insert new List<Contact>{con1, con2};
        
        Opportunity opp = new Opportunity(
            Name = 'Test Quote Opp',
            StageName = 'Prospect',
            CloseDate = System.today().addDays(5),
            AccountId = acc.Id,
            Pricebook2Id = Test.getStandardPricebookId(),
            Opportunity_tagging__c = 'Enterprise',
            Engagement_Model__c = 'Direct'
        );
        insert opp;
        
        // 2. Insert Quote with Contact1
        Quote testQuote = new Quote(
            Name = 'Test Quote Status Activation',
            OpportunityId = opp.Id,
            QuoteAccountId = acc.Id,
            ContactId = con1.Id,
            Pricebook2Id = Test.getStandardPricebookId()
        );
        
        Test.startTest();
        insert testQuote;
        
        // 3. Update Quote with Contact2
        testQuote.ContactId = con2.Id;
        QuoteTriggerHandler.hasRun = false;
        update testQuote;
        Test.stopTest();
    }

    @isTest
    static void testOpportunityContactRoleTrigger_InsertAndUpdate() {
        setupCustomSettings();
        
        // 1. Create base data
        Account acc = new Account(Name = 'Test OCR Account', Price_Book_revenue__c = rlmPricebookId, Price_Book__c = nonRlmPricebookId);
        insert acc;
        
        Contact con1 = new Contact(
            LastName = 'OCRTestContact1',
            Contact_Status__c = 'In Active',
            AccountId = acc.Id
        );
        Contact con2 = new Contact(
            LastName = 'OCRTestContact2',
            Contact_Status__c = 'In Active',
            AccountId = acc.Id
        );
        insert new List<Contact>{con1, con2};
        
        Opportunity opp = new Opportunity(
            Name = 'Test OCR Opp',
            StageName = 'Prospect',
            CloseDate = System.today().addDays(5),
            AccountId = acc.Id,
            Opportunity_tagging__c = 'Enterprise',
            Engagement_Model__c = 'Direct'
        );
        insert opp;
        
        // 2. Insert OpportunityContactRole with Contact1
        OpportunityContactRole ocr = new OpportunityContactRole(
            OpportunityId = opp.Id,
            ContactId = con1.Id,
            Role = 'Decision Maker'
        );
        
        Test.startTest();
        insert ocr;
        // 3. Update OpportunityContactRole with Contact2
        ocr.ContactId = con2.Id;
        update ocr;
        Test.stopTest();
    }

    @isTest
    static void testQuoteTrigger_InsertAndUpdate_RLM() {
        // Query the Permission Set
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Revenue_cloud_user' LIMIT 1];
        
        // Create user and assign permission set
        User u = TestDataFactory.createUser('revuser@test.com');
        insert u;
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        
        System.runAs(u) {
            setupCustomSettings();
            
            // 1. Create base data
            Account acc = new Account(Name = 'Test Quote Account RLM', Price_Book_revenue__c = rlmPricebookId, Price_Book__c = nonRlmPricebookId);
            insert acc;
            
            Contact con1 = new Contact(
                LastName = 'QuoteTestContactRLM1',
                Contact_Status__c = 'In Active',
                AccountId = acc.Id
            );
            Contact con2 = new Contact(
                LastName = 'QuoteTestContactRLM2',
                Contact_Status__c = 'In Active',
                AccountId = acc.Id
            );
            insert new List<Contact>{con1, con2};
            
            Opportunity opp = new Opportunity(
                Name = 'Test Quote Opp RLM',
                StageName = 'Prospect',
                CloseDate = System.today().addDays(5),
                AccountId = acc.Id,
                Pricebook2Id = Test.getStandardPricebookId(),
                Opportunity_tagging__c = 'Enterprise',
                Engagement_Model__c = 'Direct'
            );
            insert opp;
            
            // 2. Insert Quote with Contact1
            Quote testQuote = new Quote(
                Name = 'Test Quote Status Activation RLM',
                OpportunityId = opp.Id,
                QuoteAccountId = acc.Id,
                ContactId = con1.Id,
                Pricebook2Id = Test.getStandardPricebookId()
            );
            
            Test.startTest();
            insert testQuote;
            
            // 3. Update Quote with Contact2 & change LumpsumDiscount__c
            testQuote.ContactId = con2.Id;
            testQuote.LumpsumDiscount__c = 10;
            QuoteTriggerHandler.hasRun = false; // Reset recursion flag to cover after update logic
            update testQuote;
            Test.stopTest();
        }
    }
}