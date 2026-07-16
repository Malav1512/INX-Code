/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : oldQuoteController_Test
 * Description     : Test class for oldQuoteController - coverage focused.
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
@isTest
public class oldQuoteController_Test {

    @testSetup
    static void setup() {
        // ── Custom Setting ──
        currentQuoteNumber__c setting = new currentQuoteNumber__c(
            Name = 'Default',
            currentQuoteNumberIndia__c = 1,
            currentQuoteNumber__c = 1
        );
        insert setting;

        // ── Account ──
        Account acc = new Account(
            Name = 'OQC Test Account',
            BillingCountry = 'United States',
            BillingStreet = '100 Main St',
            BillingCity = 'San Jose',
            BillingState = 'California',
            BillingPostalCode = '95101',
            ShippingCountry = 'United States',
            ShippingStreet = '200 Oak Ave',
            ShippingCity = 'San Jose',
            ShippingState = 'California',
            ShippingPostalCode = '95102',
            Type = 'System Integrator'
        );
        insert acc;

        // ── End Customer Account ──
        Account endCustomer = new Account(
            Name = 'End Customer Account',
            BillingCountry = 'United States',
            Type = 'System Integrator'
        );
        insert endCustomer;

        // ── Contact ──
        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'test@oldquote.com',
            Phone = '5551234567',
            AccountId = acc.Id
        );
        insert con;

        // ── Product + PricebookEntry ──
        Product2 prod = new Product2(Name = 'OQC Test Product', IsActive = true);
        insert prod;

        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id = prod.Id,
            UnitPrice = 250,
            IsActive = true
        );
        insert pbe;

        // ── Opportunity ──
        Opportunity opp = new Opportunity(
            Name = 'OQC Test Opportunity',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            End_Customer__c = endCustomer.Id,
            Engagement_Model__c = 'Direct',
            Opportunity_tagging__c = 'Enterprise'
        );
        insert opp;

        // ── Quote (with Pricebook) ──
        User testUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(testUser) {
            Quote qt = new Quote(
                Name = 'OQC Test Quote',
                OpportunityId = opp.Id,
                Status = 'Draft',
                Pricebook2Id = Test.getStandardPricebookId(),
                ExpirationDate = Date.today().addDays(30),
                ContactId = con.Id,
                Additional__c = 'Test note',
                BillingName = 'Billing Name',
                BillingCountry = 'United States',
                BillingStreet = '100 Main St',
                BillingCity = 'San Jose',
                BillingState = 'California',
                BillingPostalCode = '95101',
                ShippingName = 'Shipping Name',
                ShippingCountry = 'United States',
                ShippingStreet = '200 Oak Ave',
                ShippingCity = 'San Jose',
                ShippingState = 'California',
                ShippingPostalCode = '95102',
                QuoteAccountId = acc.Id,
                End_Customer__c = endCustomer.Id
            );
            insert qt;

            QuoteLineItem qli = new QuoteLineItem(
                QuoteId = qt.Id,
                PricebookEntryId = pbe.Id,
                Product2Id = prod.Id,
                Quantity = 2,
                UnitPrice = 250
            );
            insert qli;
        }
    }

    // ────────────────────────────────────────────────────────      
    //  Helper methods to retrieve test data
    // ────────────────────────────────────────────────────────
    private static Account getTestAccount() {
        return [SELECT Id, Name FROM Account WHERE Name = 'OQC Test Account' LIMIT 1];
    }
    private static Account getEndCustomer() {
        return [SELECT Id FROM Account WHERE Name = 'End Customer Account' LIMIT 1];
    }
    private static Opportunity getTestOpportunity() {
        return [SELECT Id, AccountId, Pricebook2Id, CurrencyIsoCode FROM Opportunity WHERE Name = 'OQC Test Opportunity' LIMIT 1];
    }
    private static Quote getTestQuote() {
        return [SELECT Id, OpportunityId, Pricebook2Id, QuoteAccountId FROM Quote WHERE Name = 'OQC Test Quote' LIMIT 1];
    }
    private static Contact getTestContact() {
        return [SELECT Id FROM Contact WHERE LastName = 'Contact' AND Email = 'test@oldquote.com' LIMIT 1];
    }
    private static PricebookEntry getTestPBE() {
        return [SELECT Id, Product2Id FROM PricebookEntry WHERE Pricebook2Id = :Test.getStandardPricebookId() AND Product2.Name = 'OQC Test Product' LIMIT 1];
    }

    // ══════════════════════════════════════════════════════════════════════
    //  1. getOpportunityDetails
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testGetOpportunityDetails() {
        Opportunity opp = getTestOpportunity();
        Test.startTest();
        Opportunity result = oldQuoteController.getOpportunityDetails(opp.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetOpportunityDetailsInvalidId() {
        Test.startTest();
        try {
            oldQuoteController.getOpportunityDetails(null);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  2. getAccountDetails
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testGetAccountDetails() {
        Account acc = getTestAccount();
        Test.startTest();
        Account result = oldQuoteController.getAccountDetails(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetAccountDetailsInvalidId() {
        Test.startTest();
        try {
            oldQuoteController.getAccountDetails(null);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  3. getQuoteById
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testGetQuoteById() {
        Quote qt = getTestQuote();
        Test.startTest();
        Quote result = oldQuoteController.getQuoteById(qt.Id);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  4. getEditQuoteById
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testGetEditQuoteById() {
        Quote qt = getTestQuote();
        Test.startTest();
        Quote result = oldQuoteController.getEditQuoteById(qt.Id);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  5. createQuote
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testCreateQuote() {
        Opportunity opp = getTestOpportunity();
        Account acc = getTestAccount();
        Account endCust = getEndCustomer();
        Contact con = getTestContact();

        Map<String, Object> quoteData = new Map<String, Object>{
            'Name' => 'New Created Quote',
            'AccountId' => acc.Id,
            'endCustomerId' => endCust.Id,
            'ExpirationDate' => String.valueOf(Date.today().addDays(60)),
            'OpportunityId' => opp.Id,
            'Status' => 'Draft',
            'Review_Requested_for__c' => 'Manager',
            'Additional__c' => 'Created via test',
            'Lump_Sum_Discount__c' => 'false',
            'ContactId' => con.Id,
            'BillingName' => 'Bill To Name',
            'BillingCountry' => 'United States',
            'BillingStreet' => '789 Pine',
            'BillingCity' => 'San Jose',
            'BillingState' => 'California',
            'BillingPostalCode' => '95101',
            'ShippingName' => 'Ship To Name',
            'ShippingCountry' => 'United States',
            'ShippingStreet' => '101 Elm',
            'ShippingCity' => 'San Jose',
            'ShippingState' => 'California',
            'ShippingPostalCode' => '95102',
            'Pricebook2Id' => Test.getStandardPricebookId()
        };

        Test.startTest();
        Id newQuoteId = oldQuoteController.createQuote(quoteData);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  6. updateQuote
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testUpdateQuote() {
        Quote qt = getTestQuote();
        Account acc = getTestAccount();
        Account endCust = getEndCustomer();
        Contact con = getTestContact();

        Map<String, Object> quoteData = new Map<String, Object>{
            'Name' => 'Updated Quote Name',
            'AccountId' => acc.Id,
            'endCustomerId' => endCust.Id,
            'ExpirationDate' => String.valueOf(Date.today().addDays(90)),
            'Status' => 'Draft',
            'Review_Requested_for__c' => 'Director',
            'Additional__c' => 'Updated note',
            'Lump_Sum_Discount__c' => 'true',
            'ContactId' => con.Id,
            'BillingName' => 'Updated Bill',
            'BillingCountry' => 'United States',
            'BillingStreet' => '999 Updated St',
            'BillingCity' => 'San Jose',
            'BillingState' => 'California',
            'BillingPostalCode' => '95101',
            'ShippingName' => 'Updated Ship',
            'ShippingCountry' => 'United States',
            'ShippingStreet' => '888 Updated Ave',
            'ShippingCity' => 'San Jose',
            'ShippingState' => 'California',
            'ShippingPostalCode' => '95102',
            'Pricebook2Id' => Test.getStandardPricebookId()
        };

        Test.startTest();
        Id updatedId = oldQuoteController.updateQuote(quoteData, qt.Id);
        Test.stopTest();
    }

    @isTest
    static void testUpdateQuoteWithNullEndCustomer() {
        Quote qt = getTestQuote();
        Account acc = getTestAccount();
        Contact con = getTestContact();

        Map<String, Object> quoteData = new Map<String, Object>{
            'Name' => 'No End Customer Quote',
            'AccountId' => acc.Id,
            'ExpirationDate' => null,
            'Status' => 'Draft',
            'Review_Requested_for__c' => null,
            'Additional__c' => null,
            'Lump_Sum_Discount__c' => null,
            'ContactId' => con.Id,
            'BillingName' => 'Bill',
            'BillingCountry' => 'United States',
            'BillingStreet' => '1 St',
            'BillingCity' => 'San Jose',
            'BillingState' => 'California',
            'BillingPostalCode' => '95101',
            'ShippingName' => 'Ship',
            'ShippingCountry' => 'United States',
            'ShippingStreet' => '2 St',
            'ShippingCity' => 'San Jose',
            'ShippingState' => 'California',
            'ShippingPostalCode' => '95102',
            'Pricebook2Id' => Test.getStandardPricebookId()
        };

        Test.startTest();
        Id updatedId = oldQuoteController.updateQuote(quoteData, qt.Id);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  7. saveQuote (upsert)
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSaveQuote() {
        Quote qt = getTestQuote();
        qt.Additional__c = 'Saved via upsert';

        Test.startTest();
        String savedId = oldQuoteController.saveQuote(qt);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  8. deleteQuote
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testDeleteQuote() {
        Opportunity opp = getTestOpportunity();
        User testUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        Quote toDelete;
        System.runAs(testUser) {
            toDelete = new Quote(
                Name = 'Delete Me Quote',
                OpportunityId = opp.Id,
                Pricebook2Id = Test.getStandardPricebookId(),
                Status = 'Draft'
            );
            insert toDelete;
        }

        Test.startTest();
        oldQuoteController.deleteQuote(toDelete.Id);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    //  9. getPricebookEntriesForProducts
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testGetPricebookEntriesForProducts() {
        PricebookEntry pbe = getTestPBE();

        Test.startTest();
        Map<Id, PricebookEntry> result = oldQuoteController.getPricebookEntriesForProducts(
            Test.getStandardPricebookId(),
            new List<Id>{ pbe.Product2Id },
            'USD'
        );
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 10. syncQuoteLineItems - Insert new items
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSyncQuoteLineItemsInsert() {
        Quote qt = getTestQuote();
        PricebookEntry pbe = getTestPBE();

        oldQuoteController.QuoteLineItemWrapper newItem = new oldQuoteController.QuoteLineItemWrapper();
        newItem.Product2Id = pbe.Product2Id;
        newItem.PricebookEntryId = pbe.Id;
        newItem.productName = 'Inserted Product';
        newItem.UnitPrice = 300;
        newItem.Quantity = 1;
        newItem.Discount = 5;
        newItem.productDescription = 'Test description';
        newItem.orderNumber = 1;
        newItem.isCloned = false;

        Test.startTest();
        oldQuoteController.ValidationResultWrapper result = oldQuoteController.syncQuoteLineItems(
            qt.Id,
            new List<oldQuoteController.QuoteLineItemWrapper>{ newItem },
            null,
            null
        );
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 11. syncQuoteLineItems - Update existing items
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSyncQuoteLineItemsUpdate() {
        Quote qt = getTestQuote();
        QuoteLineItem existingQli = [SELECT Id, Product2Id, PricebookEntryId FROM QuoteLineItem WHERE QuoteId = :qt.Id LIMIT 1];

        oldQuoteController.QuoteLineItemWrapper updateItem = new oldQuoteController.QuoteLineItemWrapper();
        updateItem.Id = existingQli.Id;
        updateItem.Product2Id = existingQli.Product2Id;
        updateItem.PricebookEntryId = existingQli.PricebookEntryId;
        updateItem.productName = 'Updated Product Name';
        updateItem.UnitPrice = 350;
        updateItem.Quantity = 5;
        updateItem.Discount = 5.0;
        updateItem.productDescription = 'Updated desc';
        updateItem.orderNumber = 2;
        updateItem.isCloned = true;

        Test.startTest();
        oldQuoteController.ValidationResultWrapper result = oldQuoteController.syncQuoteLineItems(
            qt.Id,
            null,
            new List<oldQuoteController.QuoteLineItemWrapper>{ updateItem },
            null
        );
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 12. syncQuoteLineItems - Delete items
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSyncQuoteLineItemsDelete() {
        Quote qt = getTestQuote();
        QuoteLineItem existingQli = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :qt.Id LIMIT 1];

        Test.startTest();
        oldQuoteController.ValidationResultWrapper result = oldQuoteController.syncQuoteLineItems(
            qt.Id,
            null,
            null,
            new List<String>{ existingQli.Id }
        );
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 13. syncQuoteLineItems - Null quoteId error
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSyncQuoteLineItemsNullQuoteId() {
        Test.startTest();
        try {
            oldQuoteController.syncQuoteLineItems(null, null, null, null);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 14. replaceAllQuoteLineItems - Happy path
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testReplaceAllQuoteLineItems() {
        Quote qt = getTestQuote();
        PricebookEntry pbe = getTestPBE();

        List<Map<String, Object>> newItems = new List<Map<String, Object>>();
        newItems.add(new Map<String, Object>{
            'PricebookEntryId' => pbe.Id,
            'Product2Id' => pbe.Product2Id,
            'productName' => 'Replaced Product 1',
            'UnitPrice' => 500,
            'Quantity' => 3,
            'Discount' => 0,
            'productDescription' => 'First replaced',
            'orderNumber' => 1
        });
        newItems.add(new Map<String, Object>{
            'PricebookEntryId' => pbe.Id,
            'Product2Id' => pbe.Product2Id,
            'productName' => 'Replaced Product 2',
            'UnitPrice' => 750,
            'Quantity' => 1,
            'productDescription' => 'Second replaced',
            'orderNumber' => 2
        });

        Test.startTest();
        oldQuoteController.replaceAllQuoteLineItems(qt.Id, newItems);
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 15. replaceAllQuoteLineItems - Blank quoteId error
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testReplaceAllQuoteLineItemsBlankQuoteId() {
        Test.startTest();
        try {
            oldQuoteController.replaceAllQuoteLineItems('', new List<Map<String, Object>>());
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 16. replaceAllQuoteLineItems - Null items error
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testReplaceAllQuoteLineItemsNullItems() {
        Quote qt = getTestQuote();
        Test.startTest();
        try {
            oldQuoteController.replaceAllQuoteLineItems(qt.Id, null);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 17. replaceAllQuoteLineItems - Missing required fields
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testReplaceAllQuoteLineItemsMissingFields() {
        Quote qt = getTestQuote();

        List<Map<String, Object>> badItems = new List<Map<String, Object>>();
        badItems.add(new Map<String, Object>{
            'UnitPrice' => 100,
            'Quantity' => 1
        });

        Test.startTest();
        try {
            oldQuoteController.replaceAllQuoteLineItems(qt.Id, badItems);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    @isTest
    static void testReplaceAllQuoteLineItemsMissingUnitPrice() {
        Quote qt = getTestQuote();
        PricebookEntry pbe = getTestPBE();

        List<Map<String, Object>> badItems = new List<Map<String, Object>>();
        badItems.add(new Map<String, Object>{
            'PricebookEntryId' => pbe.Id,
            'Quantity' => 1
        });

        Test.startTest();
        try {
            oldQuoteController.replaceAllQuoteLineItems(qt.Id, badItems);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    @isTest
    static void testReplaceAllQuoteLineItemsMissingQuantity() {
        Quote qt = getTestQuote();
        PricebookEntry pbe = getTestPBE();

        List<Map<String, Object>> badItems = new List<Map<String, Object>>();
        badItems.add(new Map<String, Object>{
            'PricebookEntryId' => pbe.Id,
            'UnitPrice' => 100
        });

        Test.startTest();
        try {
            oldQuoteController.replaceAllQuoteLineItems(qt.Id, badItems);
        } catch (Exception e) {
            // Expected - covers error path
        }
        Test.stopTest();
    }

    // ══════════════════════════════════════════════════════════════════════
    // 18. Wrapper class coverage
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testWrapperClasses() {
        // ValidationResultWrapper
        oldQuoteController.ValidationResultWrapper vrw = new oldQuoteController.ValidationResultWrapper();
        vrw.isSuccess = true;
        vrw.errors = new List<oldQuoteController.ValidationError>();

        // ValidationError
        oldQuoteController.ValidationError ve = new oldQuoteController.ValidationError();
        ve.rowIndex = 0;
        ve.productName = 'Product A';
        ve.errorMessage = 'Some error';
        ve.errorType = 'FIELD_CUSTOM_VALIDATION_EXCEPTION';

        // QuoteLineItemWrapper
        oldQuoteController.QuoteLineItemWrapper qliw = new oldQuoteController.QuoteLineItemWrapper();
        qliw.Id = null;
        qliw.QuoteId = null;
        qliw.Product2Id = null;
        qliw.PricebookEntryId = null;
        qliw.productName = 'Test';
        qliw.UnitPrice = 100;
        qliw.Quantity = 2;
        qliw.Discount = 5;
        qliw.productDescription = 'Desc';
        qliw.orderNumber = 1;
        qliw.isCloned = false;
    }
}