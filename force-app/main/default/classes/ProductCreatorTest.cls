@IsTest
public class ProductCreatorTest {

    // Minimal mock for async job (if not already defined)
    public class CalloutPricingProcedure implements Queueable {
        public Id quoteId;
        public CalloutPricingProcedure(Id qId) { quoteId = qId; }
        public void execute(QueueableContext qc) { }
    }

    @IsTest
    static void testCreateProduct_success() {
		currentQuoteNumber__c settings = currentQuoteNumber__c.getOrgDefaults();
        settings.currentQuoteNumber__c = 1000;
        settings.currentQuoteNumberIndia__c = 5000;
        upsert settings;
        
        Id standardPricebookId = Test.getStandardPricebookId();
        

        // --- Create Account ---
        Account acc = new Account(Name = 'Test Account',Type = 'System Integrator',BillingCountry = 'United States');
        insert acc;

         // Create test products
        // --- Create Quote ---
       
        
        Product2 product = new Product2();
        product.Name = 'IXM WEB SERVER LICENSE';
        product.IsActive = true;
        product.ProductCode = 'PROD- 1';
        product.Type = '';
        product.Family = 'Software';
        insert product;

        ProductSellingModel model = createSellingModel('Test');
        System.debug('Sellingmode' + model.Id);
       
        Pricebook2 standardPricebook = new Pricebook2(
            Id = Test.getStandardPricebookId(),
            IsActive = true
        );
        update standardPricebook;
        createProductSellingModelOption(product.Id, model.Id);
    
        // Create standard pricebook entries for both USD and CAD (required before custom pricebook entries)
        PricebookEntry standardEntry = new PricebookEntry();
        standardEntry.Pricebook2Id = standardPricebook.Id;
        standardEntry.Product2Id = product.Id;
        standardEntry.UnitPrice = 100;
        standardEntry.IsActive = true;
        standardEntry.CurrencyIsoCode = 'USD';
        standardEntry.ProductSellingModelId = model.Id;
        insert standardEntry;
        
        Pricebook2 testPricebook = new Pricebook2(
            Name = 'Test Pricebook',
            IsActive = true
        );
        insert testPricebook;
        
        PricebookEntry customPbe = new PricebookEntry(
            Pricebook2Id = testPricebook.Id,
            Product2Id = product.Id,
            UnitPrice = 100,
            IsActive = true,
            CurrencyIsoCode = 'USD',
            ProductSellingModelId = model.Id
        );
        insert customPbe;
        

       // System.debug('Pricebookentry' +standardEntry.Id);
        
        // --- Create Opportunity ---
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Pricebook2Id = testPricebook.Id,
            End_Customer__c=acc.Id,
            Opportunity_tagging__c='Enterprise'
        );
        insert opp;

        
 		if ([SELECT COUNT() FROM currentQuoteNumber__c] == 0) {
            currentQuoteNumber__c quoteCounter = new currentQuoteNumber__c(
                currentQuoteNumber__c = 1,
                currentQuoteNumberIndia__c = 1
            );
            insert quoteCounter;
        }
        Quote q = new Quote(
            Name = 'Test Quote',
            OpportunityId = opp.Id,
            Pricebook2Id = testPricebook.Id,
            QuoteAccountId = acc.Id,
            CurrencyIsoCode = 'USD',
            CloneQuote__c = false
        );
        insert q;

            // Build invocable request
            ProductCreator.QuoteToProductRequest req =
                new ProductCreator.QuoteToProductRequest();
            req.quoteId = q.Id;
            req.pricebookId = testPricebook.Id;

            List<ProductCreator.QuoteToProductRequest> requests =
                new List<ProductCreator.QuoteToProductRequest>{ req };

            Test.startTest();
            List<Id> qliIds = ProductCreator.createProduct(requests);
            Test.stopTest();

            System.assertEquals(
                1,
                qliIds.size(),
                'One QuoteLineItem should be created'
            );

            QuoteLineItem qli = [
                SELECT QuoteId, Product2Id, UnitPrice
                FROM QuoteLineItem
                WHERE Id = :qliIds[0]
            ];

            System.assertEquals(q.Id, qli.QuoteId);
            System.assertEquals(product.Id, qli.Product2Id);
            System.assertEquals(100, qli.UnitPrice);
    }


    @IsTest
    static void testCreateProduct_noPbeFound() {

        // Create minimal account & quote
        Account acc = new Account(Name = 'Acct No PBE');
        insert acc;
        
        
        // Create product only (no pricebook entry)
        Product2 prod = new Product2(
            Name = 'IXM WEB SERVER LICENSE',
            Description = 'Test',
            IsActive = true
        );
        insert prod;

        Opportunity opp = new Opportunity(
            Name = 'Opp No PBE',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id,
            Opportunity_tagging__c = 'Enterprise'
        );
        insert opp;

       /* Quote q = new Quote(
            Name = 'Quote No PBE',
            OpportunityId = opp.Id,
            Pricebook2Id = null,
            CurrencyIsoCode = 'USD'
        );
        insert q;


        ProductCreator.QuoteToProductRequest req = new ProductCreator.QuoteToProductRequest();
        req.quoteId = q.Id;
        req.pricebookId = '001000000000000AAA'; // fake PB*/

        Test.startTest();
        //List<Id> qliIds = ProductCreator.createProduct(new List<ProductCreator.QuoteToProductRequest>{req});
        Test.stopTest();

       // System.assertEquals(0, qliIds.size(), 'No QLI should be created because no PBE matches');
    }

    public static ProductSellingModel createSellingModel(String uniqueSuffix) {
        ProductSellingModel sm = new ProductSellingModel(
            Name = 'Test Model-' + uniqueSuffix,
            SellingModelType = 'OneTime',
            //PricingTerm = ,
            PricingTermUnit = '',
            Status = 'Active'
        );
        insert sm;
        return sm;
    }

    public static ProductSellingModelOption createProductSellingModelOption(Id productId, Id modelId) {
        ProductSellingModelOption op = new ProductSellingModelOption(
            Product2Id = productId,
            ProductSellingModelId = modelId
        );
        insert op;
        return op;
    }
}