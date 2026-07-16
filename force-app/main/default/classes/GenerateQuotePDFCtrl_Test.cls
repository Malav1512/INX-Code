@isTest
public class GenerateQuotePDFCtrl_Test {

    @testSetup
    static void setup() {
        // ── Custom Setting ──
        currentQuoteNumber__c setting = new currentQuoteNumber__c(
            Name = 'Default',
            currentQuoteNumberIndia__c = 1,
            currentQuoteNumber__c = 1
        );
        insert setting;

        // ── Accounts ──
        Account usAccount = new Account(
            Name = 'US Test Account',
            BillingCountry = 'United States',
            Type = 'System Integrator',
            Price_Book_revenue__c = Test.getStandardPricebookId()
        );
        Account indiaAccount = new Account(
            Name = 'India Test Account',
            BillingCountry = 'India',
            Type = 'System Integrator',
            Price_Book_revenue__c = Test.getStandardPricebookId()
        );
        insert new List<Account>{ usAccount, indiaAccount };

        // ── Contacts ──
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'test@example.com',
            Phone = '1234567890',
            AccountId = usAccount.Id
        );
        insert testContact;

        // ── Product + Pricebook Entry ──
        Product2 prod = new Product2(Name = 'Test Product', IsActive = true);
        insert prod;

        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id = prod.Id,
            UnitPrice = 100,
            IsActive = true
        );
        insert pbe;

        // ── Opportunities ──
        Opportunity usOpp = new Opportunity(
            Name = 'US Test Opportunity',
            AccountId = usAccount.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            End_Customer__c = usAccount.Id,
            Engagement_Model__c = 'Direct',
            Opportunity_tagging__c = 'Enterprise'
        );
        Opportunity indiaOpp = new Opportunity(
            Name = 'India Test Opportunity',
            AccountId = indiaAccount.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            End_Customer__c = indiaAccount.Id,
            Engagement_Model__c = 'Direct',
            Opportunity_tagging__c = 'Enterprise'
        );
        insert new List<Opportunity>{ usOpp, indiaOpp };

        User testUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(testUser) {
            // ── US Quote (with Additional Comments & States) ──
            Quote usQuote = new Quote(
                Name = 'US Test Quote',
                OpportunityId = usOpp.Id,
                Status = 'Draft',
                Pricebook2Id = Test.getStandardPricebookId(),
                ExpirationDate = Date.today().addDays(30),
                ContactId = testContact.Id,
                Additional__c = 'Some additional comments here',
                Notes__c = 'Payment terms: 100% advance with PO...',
                BillingCountry = 'United States',
                BillingState = 'California',
                BillingCity = 'San Francisco',
                BillingStreet = '123 Main St',
                BillingPostalCode = '94105',
                ShippingCountry = 'United States',
                ShippingState = 'California',
                ShippingCity = 'San Francisco',
                ShippingStreet = '123 Main St',
                ShippingPostalCode = '94105',
                BillingName = 'US Bill To',
                ShippingName = 'US Ship To'
            );
            insert usQuote;

            // Line item WITH discount
            QuoteLineItem qliWithDiscount = new QuoteLineItem(
                QuoteId = usQuote.Id,
                PricebookEntryId = pbe.Id,
                Quantity = 2,
                UnitPrice = 100.567,
                Discount = 10
            );
            // Line item WITHOUT discount
            QuoteLineItem qliNoDiscount = new QuoteLineItem(
                QuoteId = usQuote.Id,
                PricebookEntryId = pbe.Id,
                Quantity = 1,
                UnitPrice = 200.5
            );
            insert new List<QuoteLineItem>{ qliWithDiscount, qliNoDiscount };

            // ── India Quote (no Additional comments, empty states) ──
            Quote indiaQuote = new Quote(
                Name = 'India Test Quote',
                OpportunityId = indiaOpp.Id,
                Status = 'Draft',
                Pricebook2Id = Test.getStandardPricebookId(),
                ExpirationDate = Date.today().addDays(30),
                BillingCountry = 'India',
                BillingCity = 'Mumbai',
                BillingStreet = '456 MG Road',
                BillingPostalCode = '400001',
                ShippingCountry = 'India',
                ShippingCity = 'Mumbai',
                ShippingStreet = '456 MG Road',
                ShippingPostalCode = '400001',
                BillingName = 'India Bill To',
                ShippingName = 'India Ship To'
            );
            insert indiaQuote;

            // Line item for India quote (no discount)
            QuoteLineItem indiaQli = new QuoteLineItem(
                QuoteId = indiaQuote.Id,
                PricebookEntryId = pbe.Id,
                Quantity = 3,
                UnitPrice = 5000
            );
            insert indiaQli;
        }
    }

    // ──────────────────────────────────────────────────────────────────────
    //  Test: US Quote (USD path, with Additional comments, states present,
    //        line items with & without discount)
    // ──────────────────────────────────────────────────────────────────────
    @isTest
    static void testUSQuote() {
        Quote usQuote = [SELECT Id FROM Quote WHERE Name = 'US Test Quote' LIMIT 1];

        PageReference myVfPage = Page.GenerateQuotePDF;
        Test.setCurrentPage(myVfPage);
        ApexPages.currentPage().getParameters().put('Id', usQuote.Id);
        ApexPages.currentPage().getParameters().put('ObjectName', 'isQuote');

        Test.startTest();
        GenerateQuotePDFCtrl ctrl = new GenerateQuotePDFCtrl();
        Test.stopTest();

        // Core assertions
        System.assertEquals(usQuote.Id, ctrl.id, 'Quote Id should match');
        System.assertEquals('isQuote', ctrl.objectName, 'ObjectName should be isQuote');
        System.assertNotEquals(null, ctrl.quote, 'Quote wrapper should not be null');
        System.assertEquals(usQuote.Id, ctrl.quote.Id, 'Wrapper Quote Id should match');

        // Additional comments should be prefixed with "- "
        System.assert(ctrl.quote.AdditionalComments.startsWith('- '), 'Additional comments should be prefixed with dash');

        // US address → showInidanAddress = false
        System.assertEquals(false, ctrl.showInidanAddress, 'showInidanAddress should be false for US');

        // Both states populated → showState = true
        System.assertEquals(true, ctrl.showState, 'showState should be true when both billing and shipping state exist');

        // USD currency → price starts with $
        System.assert(ctrl.quote.TotalPrice.startsWith('$'), 'Total price should start with $ for USD');

        // Line items present
        System.assertNotEquals(null, ctrl.quote.QuoteLineItems, 'QuoteLineItems should not be null');
        System.assert(ctrl.quote.QuoteLineItems.size() >= 2, 'Should have at least 2 line items');

        // Discount column should be visible (one item has 10% discount)
        System.assertEquals(true, ctrl.showDiscountColumn, 'showDiscountColumn should be true when a discount exists');
        System.assertEquals(false, ctrl.hideDiscountColumn, 'hideDiscountColumn should be false when a discount exists');
    }

    // ──────────────────────────────────────────────────────────────────────
    //  Test: India Quote (INR path, null Additional comments,
    //        empty states, India address)
    // ──────────────────────────────────────────────────────────────────────
    @isTest
    static void testIndiaQuote() {
        Quote indiaQuote = [SELECT Id FROM Quote WHERE Name = 'India Test Quote' LIMIT 1];

        PageReference myVfPage = Page.GenerateQuotePDF;
        Test.setCurrentPage(myVfPage);
        ApexPages.currentPage().getParameters().put('Id', indiaQuote.Id);
        ApexPages.currentPage().getParameters().put('ObjectName', 'isQuote');

        Test.startTest();
        GenerateQuotePDFCtrl ctrl = new GenerateQuotePDFCtrl();
        Test.stopTest();

        // Core assertions
        System.assertEquals(indiaQuote.Id, ctrl.id, 'Quote Id should match');
        System.assertNotEquals(null, ctrl.quote, 'Quote wrapper should not be null');

        // India address → showInidanAddress = true
        System.assertEquals(true, ctrl.showInidanAddress, 'showInidanAddress should be true for India');

        // No states → showState = false
        System.assertEquals(false, ctrl.showState, 'showState should be false when states are empty/null');

        // No discount on the line item → showDiscountColumn = false
        System.assertEquals(false, ctrl.showDiscountColumn, 'showDiscountColumn should be false when no discounts');
        System.assertEquals(true, ctrl.hideDiscountColumn, 'hideDiscountColumn should be true when no discounts');
    }

    // ──────────────────────────────────────────────────────────────────────
    //  Test: formatDecimal static method - various edge cases
    // ──────────────────────────────────────────────────────────────────────
    @isTest
    static void testFormatDecimalNoDecimalPart() {
        // Whole number → should append ".00"
        String result = GenerateQuotePDFCtrl.formatDecimal(1000);
        System.assert(result.contains('.00'), 'Whole number should end with .00: ' + result);
    }

    @isTest
    static void testFormatDecimalTwoDigitDecimal() {
        // Exactly 2 decimal digits → no rounding needed
        String result = GenerateQuotePDFCtrl.formatDecimal(1234.56);
        System.assert(result.contains('.56'), 'Two-digit decimal should be preserved: ' + result);
    }

    @isTest
    static void testFormatDecimalSingleDigitDecimal() {
        // 1 decimal digit → should pad with zero
        String result = GenerateQuotePDFCtrl.formatDecimal(500.5);
        System.assert(result.contains('.50'), 'Single-digit decimal should be padded: ' + result);
    }

    @isTest
    static void testFormatDecimalMultiDigitDecimal() {
        // > 2 decimal digits → should round
        String result = GenerateQuotePDFCtrl.formatDecimal(99.567);
        System.assertNotEquals(null, result, 'Should return a non-null formatted string');
        System.assert(result.contains('.'), 'Result should contain a decimal point: ' + result);
    }

    @isTest
    static void testFormatDecimalEdgeCaseRounding() {
        // Edge case where rounding affects integer part (>= 995)
        String result = GenerateQuotePDFCtrl.formatDecimal(99.9999);
        System.assertNotEquals(null, result, 'Edge case rounding should return a value');
    }

    // ──────────────────────────────────────────────────────────────────────
    //  Test: hasDiscount method directly
    //  NOTE: The constructor always calls hasDiscount(quote.QuoteLineItems),
    //  so we must initialise the controller with a valid Quote page param
    //  first, then call hasDiscount again with our custom wrapper lists.
    // ──────────────────────────────────────────────────────────────────────
    @isTest
    static void testHasDiscountWithDiscounts() {
        // Set up a valid controller first (required to avoid NPE in constructor)
        Quote usQuote = [SELECT Id FROM Quote WHERE Name = 'US Test Quote' LIMIT 1];
        PageReference myVfPage = Page.GenerateQuotePDF;
        Test.setCurrentPage(myVfPage);
        ApexPages.currentPage().getParameters().put('Id', usQuote.Id);
        ApexPages.currentPage().getParameters().put('ObjectName', 'isQuote');

        GenerateQuotePDFCtrl ctrl = new GenerateQuotePDFCtrl();

        // Build custom line items with a valid discount
        List<GenerateQuotePDFCtrl.QuoteLineItemWrapper> items = new List<GenerateQuotePDFCtrl.QuoteLineItemWrapper>();

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item1 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item1.Discount = '10%';
        items.add(item1);

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item2 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item2.Discount = '-';
        items.add(item2);

        Boolean result = ctrl.hasDiscount(items);
        System.assertEquals(true, result, 'Should return true when at least one item has a valid discount');
    }

    @isTest
    static void testHasDiscountWithoutDiscounts() {
        // Set up a valid controller first (required to avoid NPE in constructor)
        Quote usQuote = [SELECT Id FROM Quote WHERE Name = 'US Test Quote' LIMIT 1];
        PageReference myVfPage = Page.GenerateQuotePDF;
        Test.setCurrentPage(myVfPage);
        ApexPages.currentPage().getParameters().put('Id', usQuote.Id);
        ApexPages.currentPage().getParameters().put('ObjectName', 'isQuote');

        GenerateQuotePDFCtrl ctrl = new GenerateQuotePDFCtrl();

        // Build custom line items with NO valid discounts
        List<GenerateQuotePDFCtrl.QuoteLineItemWrapper> items = new List<GenerateQuotePDFCtrl.QuoteLineItemWrapper>();

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item1 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item1.Discount = '-';
        items.add(item1);

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item2 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item2.Discount = '';
        items.add(item2);

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item3 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item3.Discount = null;
        items.add(item3);

        GenerateQuotePDFCtrl.QuoteLineItemWrapper item4 = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        item4.Discount = '0.00%';
        items.add(item4);

        Boolean result = ctrl.hasDiscount(items);
        System.assertEquals(false, result, 'Should return false when no items have a valid discount');
    }

    // ──────────────────────────────────────────────────────────────────────
    //  Test: Wrapper class property accessors
    // ──────────────────────────────────────────────────────────────────────
    @isTest
    static void testWrapperClasses() {
        // QuoteWrapper
        GenerateQuotePDFCtrl.QuoteWrapper qw = new GenerateQuotePDFCtrl.QuoteWrapper();
        qw.Id = null;
        qw.Name = 'Test';
        qw.CreatedDate = DateTime.now();
        qw.ExpirationDate = Date.today();
        qw.QuoteNumberConstant = 'QN-001';
        qw.PaymentTerms = 'Net 30';
        qw.Incoterms = 'FOB';
        qw.AccountId = null;
        qw.BillingCountry = 'US';
        qw.BillingState = 'CA';
        qw.BillingCity = 'SF';
        qw.BillingStreet = '123 Main';
        qw.BillingPostalCode = '94105';
        qw.ShippingCountry = 'US';
        qw.ShippingState = 'CA';
        qw.ShippingCity = 'SF';
        qw.ShippingStreet = '456 Oak';
        qw.ShippingPostalCode = '94106';
        qw.TaxIdNumber = 'TAX123';
        qw.ContactEmail = 'test@test.com';
        qw.ContactPhone = '555-1234';
        qw.ContactName = 'John';
        qw.TotalPrice = '$1,000.00';
        qw.CurrencyIsoCode = 'USD';
        qw.AdditionalComments = 'Comments';
        qw.Notes = 'Some Notes';
        qw.QuoteLineItems = new List<GenerateQuotePDFCtrl.QuoteLineItemWrapper>();
        qw.Status = 'Draft';
        qw.ShowButton = true;
        qw.BillToName = 'Bill To';
        qw.ShipToName = 'Ship To';
        qw.CustomerNumber = 'CUST-001';

        System.assertEquals('Test', qw.Name);
        System.assertEquals('Draft', qw.Status);

        // QuoteLineItemWrapper
        GenerateQuotePDFCtrl.QuoteLineItemWrapper qliw = new GenerateQuotePDFCtrl.QuoteLineItemWrapper();
        qliw.Id = null;
        qliw.ProductName = 'Product';
        qliw.Quantity = 5;
        qliw.UnitPrice = '$100.00';
        qliw.TotalPrice = '$500.00';
        qliw.ListPrice = '$110.00';
        qliw.Discount = '10%';
        qliw.Description = 'A product';

        System.assertEquals('Product', qliw.ProductName);
        System.assertEquals(5, qliw.Quantity);
    }
}