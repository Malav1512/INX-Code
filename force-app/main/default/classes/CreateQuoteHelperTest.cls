@isTest
private class CreateQuoteHelperTest {

    @TestSetup
    static void setup() {
        // Create required test data using factory
        RevenueTestDataFactory.setupRevenueTestData();
    }

    @isTest
    static void testCreateQuote_Success() {
        // -------------------------------------------------
        // GIVEN - prepare input using existing test data
        // -------------------------------------------------
        Opportunity testOpp = [
            SELECT Id, AccountId, End_Customer__c
            FROM Opportunity
            WHERE Name = 'Honey Opp'
            LIMIT 1
        ];

        CreateQuoteHelper.QuoteInput input = new CreateQuoteHelper.QuoteInput();
        input.opportunityId   = testOpp.Id;
        input.quoteName       = 'Test Honey Quote - ' + Datetime.now().format('yyyyMMdd HHmmss');
        input.quoteAccountId  = testOpp.AccountId;
        input.endCustomer     = testOpp.End_Customer__c;

        List<CreateQuoteHelper.QuoteInput> inputs = new List<CreateQuoteHelper.QuoteInput>{ input };

        Test.startTest();

        // -------------------------------------------------
        // WHEN - invoke the method
        // -------------------------------------------------
        List<CreateQuoteHelper.QuoteResult> results = CreateQuoteHelper.createQuote(inputs);

        Test.stopTest();

        // -------------------------------------------------
        // THEN - verify results
        // -------------------------------------------------
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertNotEquals(null, results[0].quoteId, 'Quote ID should be populated');

        Id newQuoteId = results[0].quoteId;

        // Verify the created Quote
        Quote createdQuote = [
            SELECT Id, Name, OpportunityId, QuoteAccountId, End_Customer__c,
                   Status, Created_In_Initial__c
            FROM Quote
            WHERE Id = :newQuoteId
            LIMIT 1
        ];

        System.assertEquals(input.quoteName,       createdQuote.Name);
        System.assertEquals(input.opportunityId,   createdQuote.OpportunityId);
        System.assertEquals(input.quoteAccountId,  createdQuote.QuoteAccountId);
        System.assertEquals(input.endCustomer,     createdQuote.End_Customer__c);
        System.assertEquals('Initial',             createdQuote.Status);
        System.assertEquals(true,                  createdQuote.Created_In_Initial__c,
            'Created_In_Initial__c should be true for initial creation');

        // Verify Opportunity was synced by the Queueable job (runs due to Test.stopTest())
        Opportunity updatedOpp = [
            SELECT Id, SyncedQuoteId
            FROM Opportunity
            WHERE Id = :testOpp.Id
            LIMIT 1
        ];

        System.assertEquals(newQuoteId, updatedOpp.SyncedQuoteId,
            'Opportunity should be synced to the newly created Quote after queueable execution');
    }

    @isTest
    static void testCreateQuote_MultipleInputs() {
        // -------------------------------------------------
        // GIVEN
        // -------------------------------------------------
        List<Opportunity> opps = [
            SELECT Id, AccountId, End_Customer__c, Name
            FROM Opportunity
            WHERE Name IN ('Honey Opp', 'Lenel Opp')
        ];

        System.assertEquals(2, opps.size(), 'Expected two opportunities from factory');

        List<CreateQuoteHelper.QuoteInput> inputs = new List<CreateQuoteHelper.QuoteInput>();

        for (Opportunity opp : opps) {
            CreateQuoteHelper.QuoteInput inp = new CreateQuoteHelper.QuoteInput();
            inp.opportunityId   = opp.Id;
            inp.quoteName       = 'Bulk Test Quote for ' + opp.Name;
            inp.quoteAccountId  = opp.AccountId;
            inp.endCustomer     = opp.End_Customer__c;
            inputs.add(inp);
        }

        Test.startTest();

        // -------------------------------------------------
        // WHEN
        // -------------------------------------------------
        List<CreateQuoteHelper.QuoteResult> results = CreateQuoteHelper.createQuote(inputs);

        Test.stopTest();

        // -------------------------------------------------
        // THEN
        // -------------------------------------------------
        System.assertEquals(2, results.size(), 'Should create two quotes');

        // Collect quote IDs
        Set<Id> quoteIds = new Set<Id>();
        Map<Id, Id> oppIdToQuoteId = new Map<Id, Id>();

        for (Integer i = 0; i < results.size(); i++) {
            Id quoteId = results[i].quoteId;
            System.assertNotEquals(null, quoteId);
            quoteIds.add(quoteId);
            oppIdToQuoteId.put(inputs[i].opportunityId, quoteId);
        }

        // Verify Quotes
        List<Quote> quotes = [
            SELECT Id, OpportunityId, Status, Created_In_Initial__c
            FROM Quote
            WHERE Id IN :quoteIds
        ];

        System.assertEquals(2, quotes.size());

        for (Quote q : quotes) {
            System.assertEquals('Initial', q.Status);
            System.assertEquals(true, q.Created_In_Initial__c);
        }

        // Verify Opportunities were synced
        List<Opportunity> updatedOpps = [
            SELECT Id, SyncedQuoteId
            FROM Opportunity
            WHERE Id IN :oppIdToQuoteId.keySet()
        ];

        System.assertEquals(2, updatedOpps.size());

        for (Opportunity opp : updatedOpps) {
            Id expectedQuoteId = oppIdToQuoteId.get(opp.Id);
            System.assertEquals(expectedQuoteId, opp.SyncedQuoteId,
                'Opportunity should be synced to its corresponding new Quote');
        }
    }

    @isTest
    static void testCreateQuote_MissingRequiredFields() {
        // -------------------------------------------------
        // GIVEN - invalid input (missing required fields)
        // -------------------------------------------------
        CreateQuoteHelper.QuoteInput input = new CreateQuoteHelper.QuoteInput();
        // opportunityId and name are required → left blank on purpose

        List<CreateQuoteHelper.QuoteInput> inputs = new List<CreateQuoteHelper.QuoteInput>{ input };

        Test.startTest();

        // -------------------------------------------------
        // WHEN + THEN - expect DML exception
        // -------------------------------------------------
        try {
            CreateQuoteHelper.createQuote(inputs);
            System.assert(false, 'Should have thrown DmlException due to missing required fields');
        } catch (DmlException e) {
            System.assert(e.getMessage().contains('REQUIRED_FIELD_MISSING') ||
                         e.getMessage().contains('OpportunityId') ||
                         e.getMessage().contains('Name'),
                'Expected required field missing error - got: ' + e.getMessage());
        }

        Test.stopTest();
    }
}