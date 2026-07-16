@isTest
public class OpportunityCloseStatusHandlerTest {

@testSetup
static void setupData() {

    // FIX #1 — Create org default for Quote counter (prevents NULL)
    currentQuoteNumber__c counter = new currentQuoteNumber__c(
        SetupOwnerId = UserInfo.getOrganizationId(),
        currentQuoteNumber__c = 1,
        currentQuoteNumberIndia__c = 1
    );
    insert counter;

    // Always available in tests
    Id standardPBId = Test.getStandardPricebookId();

    // Create product
    Product2 p = new Product2(Name = 'Test Product', IsActive = true);
    insert p;

    // Create pricebook entry
    PricebookEntry pbe = new PricebookEntry(
        Product2Id = p.Id,
        Pricebook2Id = standardPBId,
        UnitPrice = 100,
        IsActive = true
    );
    insert pbe;

    // Create account
    Account acc = new Account(Name = 'Test Account', BillingCountry = 'India');
    insert acc;

    // Opportunities must have Pricebook
    Opportunity oppWithNullQuote = new Opportunity(
        Name = 'Opp With Null Quote',
        StageName = 'Prospecting',
        CloseDate = Date.today().addDays(10),
        AccountId = acc.Id,
        End_Customer__c = acc.Id,
        Opportunity_tagging__c = 'Industrial',
        Pricebook2Id = standardPBId
    );
    Opportunity oppAllGood = new Opportunity(
        Name = 'Opp All Quotes Good',
        StageName = 'Prospecting',
        CloseDate = Date.today().addDays(10),
        AccountId = acc.Id,
        End_Customer__c = acc.Id,
        Opportunity_tagging__c = 'Industrial',
        Pricebook2Id = standardPBId
    );

    insert new List<Opportunity>{ oppWithNullQuote, oppAllGood };

    // FIX #2 — Quotes must have AccountId (required for your trigger)
    Quote q1 = new Quote(
        Name = 'Quote Missing Status',
        OpportunityId = oppWithNullQuote.Id,
        Pricebook2Id = standardPBId,
        QuoteAccountId = acc.Id,
        Quote_Award_Status__c = null
    );

    Quote q2 = new Quote(
        Name = 'Quote With Status',
        OpportunityId = oppAllGood.Id,
        Pricebook2Id = standardPBId,
        QuoteAccountId = acc.Id,
        Quote_Award_Status__c = 'Closed-Won'
    );

    insert new List<Quote>{ q1, q2 };
}



    // ==========================================
    // ❌ TEST: Should throw error when closing Opp with NULL Quote status
    // ==========================================
    @isTest
    static void testCloseOpportunityWithNullQuoteStatus() {

        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity WHERE Name = 'Opp With Null Quote' LIMIT 1
        ];

        opp.StageName = 'Order Received';  // Try closing

        Test.startTest();
        Database.SaveResult result = Database.update(opp, false);
        Test.stopTest();

        System.assertEquals(false, result.isSuccess(), 
            'Opportunity should NOT save because a related Quote has NULL status.');

        System.assertEquals(
            true, 
            result.getErrors()[0].getMessage().contains('Quote Award Status'),
            'Error message should mention missing Quote Award Status.'
        );
    }


    // ==========================================
    // ✅ TEST: Should allow closing when all Quotes have status
    // ==========================================
    @isTest
    static void testCloseOpportunityWithoutNullStatus() {

        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity WHERE Name = 'Opp All Quotes Good' LIMIT 1
        ];

        opp.StageName = 'Order Received'; // Valid close

        Test.startTest();
        Database.SaveResult result = Database.update(opp, false);
        Test.stopTest();

        System.assertEquals(true, result.isSuccess(),
            'Opportunity should save successfully when Quote statuses are valid.');
    }
    
    @isTest
static void testCloseOpportunityMissingEndCustomer() {

    Opportunity opp = [
        SELECT Id, StageName, End_Customer__c
        FROM Opportunity
        WHERE Name = 'Opp All Quotes Good'
        LIMIT 1
    ];

    // Remove End Customer
    opp.End_Customer__c = null;
    opp.StageName = 'Order Received';

    Test.startTest();
    Database.SaveResult result = Database.update(opp, false);
    Test.stopTest();

    System.assertEquals(false, result.isSuccess(),
        'Opportunity should NOT save because End Customer is missing.');

    System.assert(
        result.getErrors()[0].getMessage().contains('End Customer'),
        'Error message should mention missing End Customer.'
    );
}
}