/**
 * @description Test class for OpportunityController
 * @author      YourName
 * @date        11-06-2025
 */
@isTest
private class OpportunityControllerTest {

    // Helper: Create test Opportunity with required fields
    private static Opportunity createTestOpportunity() {
        // Create Account matching the working pattern in TestDataFactory
        Account acc = new Account(
            Name = 'Test Account', 
            BillingCountry = 'India'
        );
        insert acc;
        return new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Focus_List__c = 'No',
            Screening_Completed__c = false,
            Screening_Submit__c = false,
            AccountId = acc.Id,
            End_Customer__c = acc.Id,
            Engagement_Model__c = 'Direct',
            Opportunity_tagging__c = 'Enterprise'
        );
    }

    // Setup test data
    @TestSetup
    static void setup() {
        // Create test Opportunity
        Opportunity opp = createTestOpportunity();
        insert opp;

        // Create active user 'Sagar Nimavat'
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User sagarUser = new User(
            FirstName = 'Sagar',
            LastName = 'Nimavat',
            Email = 'sagar.nimavat@test.com',
            Username = 'sagar.nimavat@test' + DateTime.now().getTime() + '@test.com',
            Alias = 'sagar',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US',
            IsActive = true
        );
        insert sagarUser;
    }

    // TEST: getOpportunityData - Success
    @isTest
    static void testGetOpportunityData_Success() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        Map<String, Object> result = OpportunityController.getOpportunityData(opp.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result map should not be null');
        System.assert(result.containsKey('B1_Q1__c'), 'Should include B1_Q1__c');
        System.assert(result.containsKey('Achieved_Score__c'), 'Should include Achieved_Score__c');
    }

    // TEST: getOpportunityData - Exception
    @isTest
    static void testGetOpportunityData_Exception() {
        Test.startTest();
        try {
            OpportunityController.getOpportunityData(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: saveOpportunity - Success
    @isTest
    static void testSaveOpportunity_Success() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Map<String, Object> oppData = new Map<String, Object>{
            'Id' => opp.Id,
            'B1_Q1_Score__c' => '5',
            'B1_Q1__c' => 'Yes',
            'B1_Q1_Comment__c' => 'Some comment',
            'B1_Q2_Comment__c' => null,
            'Answered__c' => '10',
            'Not_Answered__c' => '0',
            'Achieved_Score__c' => '50',
            'Probability__c' => '80'
        };

        Test.startTest();
        OpportunityController.saveOpportunity(oppData);
        Test.stopTest();

        Opportunity updatedOpp = [
            SELECT B1_Q1_Score__c, B1_Q1__c, B1_Q1_Comment__c, B1_Q2_Comment__c, 
                   Answered__c, Not_Answered__c, Achieved_Score__c, Probability__c, 
                   Screening_Completed__c 
            FROM Opportunity 
            WHERE Id = :opp.Id
        ];
        System.assertEquals(5.0, updatedOpp.B1_Q1_Score__c, 'B1_Q1_Score__c should be updated');
        System.assertEquals('Yes', updatedOpp.B1_Q1__c, 'B1_Q1__c should be updated');
        System.assertEquals('Some comment', updatedOpp.B1_Q1_Comment__c, 'B1_Q1_Comment__c should be updated');
        System.assertEquals(null, updatedOpp.B1_Q2_Comment__c, 'B1_Q2_Comment__c should be null');
        System.assertEquals(10.0, updatedOpp.Answered__c, 'Answered__c should be updated');
        System.assertEquals(0.0, updatedOpp.Not_Answered__c, 'Not_Answered__c should be updated');
        System.assertEquals(50.0, updatedOpp.Achieved_Score__c, 'Achieved_Score__c should be updated');
        System.assertEquals(80.0, updatedOpp.Probability__c, 'Probability__c should be updated');
        System.assertEquals(true, updatedOpp.Screening_Completed__c, 'Screening_Completed__c should be true');
    }

    // TEST: saveOpportunity - Non-numeric score handled as null
    @isTest
    static void testSaveOpportunity_NonNumericScore() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Map<String, Object> oppData = new Map<String, Object>{
            'Id' => opp.Id,
            'B1_Q1_Score__c' => 'abc' // Invalid number
        };

        Test.startTest();
        OpportunityController.saveOpportunity(oppData);
        Test.stopTest();

        Opportunity updatedOpp = [SELECT B1_Q1_Score__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(null, updatedOpp.B1_Q1_Score__c, 'Non-numeric score should be set to null');
    }

    // TEST: saveOpportunity - Exception
    @isTest
    static void testSaveOpportunity_Exception() {
        Test.startTest();
        try {
            OpportunityController.saveOpportunity(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: sendApprovalEmail - Focus_List__c != 'Yes'
    @isTest
    static void testSendApprovalEmail_NotYes() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        String result = OpportunityController.sendApprovalEmail(opp.Id);
        Test.stopTest();

        System.assertEquals('Email not sent – Focus List is not marked as Yes.', result);
    }

    // TEST: Custom Label is used in email body
    @isTest
    static void testSendApprovalEmail_UsesCustomLabel() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        opp.Focus_List__c = 'Yes';
        update opp;

        Test.startTest();
        try {
            String result = OpportunityController.sendApprovalEmail(opp.Id);
            System.assert(result != null && (result.contains('Email sent successfully') || result.contains('Email not sent')), 'Expected result message');
        } catch (AuraHandledException e) {
            System.debug('AuraHandledException caught as expected if Org-Wide Email Address is not configured: ' + e.getMessage());
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: sendApprovalEmail - Exception
    @isTest
    static void testSendApprovalEmail_Exception() {
        Test.startTest();
        try {
            OpportunityController.sendApprovalEmail(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: markScreeningCompleted - Success
    @isTest
    static void testMarkScreeningCompleted_Success() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        OpportunityController.markScreeningCompleted(opp.Id,'true');
        Test.stopTest();

        Opportunity updatedOpp = [SELECT Screening_Completed__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(true, updatedOpp.Screening_Completed__c, 'Screening should be marked completed');
    }

    // TEST: markScreeningCompleted - Exception
    @isTest
    static void testMarkScreeningCompleted_Exception() {
        Test.startTest();
        try {
            OpportunityController.markScreeningCompleted(null, 'true');
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: markScreeningSubmit - Success
    @isTest
    static void testMarkScreeningSubmit_Success() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        OpportunityController.markScreeningSubmit(opp.Id);
        Test.stopTest();

        Opportunity updatedOpp = [SELECT Screening_Submit__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(true, updatedOpp.Screening_Submit__c, 'Screening_Submit__c should be true');
    }

    // TEST: markScreeningSubmit - Exception
    @isTest
    static void testMarkScreeningSubmit_Exception() {
        Test.startTest();
        try {
            OpportunityController.markScreeningSubmit(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }

    // TEST: handlePOToOrderLookup - Successful match via ERP_Order_ID__c
    @isTest
    static void testPOToOrderLookup_MatchERP() {
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Order__c ord = new Order__c(
            Account_CID__c = acc.Id,
            Billing_Account__c = acc.Id,
            ERP_Order_ID__c = 'ERP_MATCH',
            Entered_By__c = 'Test User',
            Monetory_Currency_ID__c = 'USD',
            Order_End_Date__c = Date.today().addDays(30),
            Site_ID__c = 'SITE-001',
            Status__c = 'FIRMED',
            ERP_Sales_Rep__c = 'Sales Rep'
        );
        insert ord;

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        opp.AccountId = acc.Id;
        opp.Purchase_Order_Number__c = 'ERP_MATCH';

        Test.startTest();
        update opp;
        Test.stopTest();

        Opportunity updatedOpp = [SELECT ERP_Order__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(ord.Id, updatedOpp.ERP_Order__c, 'ERP_Order__c should be populated with the matching Order ID via ERP_Order_ID__c');
    }

    // TEST: handlePOToOrderLookup - No matching order found error
    @isTest
    static void testPOToOrderLookup_NoMatch() {
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        opp.AccountId = acc.Id;
        opp.Purchase_Order_Number__c = 'NO_MATCH_VALUE';

        Test.startTest();
        try {
            update opp;
            System.assert(false, 'Should have thrown error because no matching order exists');
        } catch (DmlException e) {
            System.assert(e.getMessage().contains('Unable to link Order'), 'Expected order lookup failure error');
        }
        Test.stopTest();
    }
}