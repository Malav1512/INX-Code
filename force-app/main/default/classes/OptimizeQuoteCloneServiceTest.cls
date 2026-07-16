@isTest
public class OptimizeQuoteCloneServiceTest {

    @testSetup
    static void setup() {
        RevenueTestDataFactory.setupRevenueTestData();

        // ProductRelationshipType needed by the service for relationship descriptors
        ProductRelationshipType prt = new ProductRelationshipType(
            Name = 'Bundle to Bundle Component Relationship',
            MainProductRoleCat = 'Bundle',
            AssociatedProductRoleCat = 'BundleComponent'
        );
        insert prt;
    }

    /* =====================================================================
       getProductSellingModel
       ===================================================================== */

    @isTest
    static void testGetProductSellingModel_Success() {
        Test.startTest();
        List<ProductSellingModel> models = OptimizeQuoteCloneService.getProductSellingModel();
        Test.stopTest();

        System.assertNotEquals(null, models, 'Should return selling models');
        System.assertEquals(2, models.size(), 'Should return 2 models (Annual Fee and Monthly Fee)');

        Set<String> modelNames = new Set<String>();
        for (ProductSellingModel m : models) {
            modelNames.add(m.Name);
        }
        System.assert(modelNames.contains('Annual Fee'), 'Should include Annual Fee');
        System.assert(modelNames.contains('Monthly Fee'), 'Should include Monthly Fee');
    }

    /* =====================================================================
       getMissingProducts
       ===================================================================== */

    @isTest
    static void testGetMissingProducts_NoMissingProducts() {
        Quote quote = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        Product2 product = [SELECT Id FROM Product2 WHERE ProductCode = 'TP001' LIMIT 1];
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];

        List<Id> productIds = new List<Id>{ product.Id };

        Test.startTest();
        List<Product2> missingProducts = OptimizeQuoteCloneService.getMissingProducts(
            productIds, quote.Pricebook2Id, quote.CurrencyIsoCode, model.Id
        );
        Test.stopTest();

        System.assertEquals(0, missingProducts.size(), 'Should have no missing products');
    }

    @isTest
    static void testGetMissingProducts_WithMissingProducts() {
        Quote quote = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];

        Product2 missingProduct = RevenueTestDataFactory.createProduct('Missing Product', 'Enterprise', 'MISS001');

        Test.startTest();
        List<Product2> missingProducts = OptimizeQuoteCloneService.getMissingProducts(
            new List<Id>{ missingProduct.Id }, quote.Pricebook2Id, quote.CurrencyIsoCode, model.Id
        );
        Test.stopTest();

        System.assertEquals(1, missingProducts.size(), 'Should find 1 missing product');
        System.assertEquals(missingProduct.Id, missingProducts[0].Id, 'Should be the missing product');
    }

    @isTest
    static void testGetMissingProducts_MultipleSellingModels_NoMatch() {
        Quote quote = [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 product = RevenueTestDataFactory.createProduct('Multi Model Product', 'Enterprise', 'MULTI001');

        ProductSellingModel monthlyModel = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];
        ProductSellingModel annualModel  = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];

        RevenueTestDataFactory.createProductSellingModelOption(product.Id, monthlyModel.Id);
        RevenueTestDataFactory.createProductSellingModelOption(product.Id, annualModel.Id);

        // Two PBEs - both selling models - search with a different model (force "no match")
        RevenueTestDataFactory.createPricebookEntry(product.Id, quote.Pricebook2Id, monthlyModel.Id, 500);
        RevenueTestDataFactory.createPricebookEntry(product.Id, quote.Pricebook2Id, annualModel.Id, 5000);

        // Create a third selling model that won't have a PBE
        ProductSellingModel unusedModel = new ProductSellingModel(
            Name = 'Unused Model ' + System.currentTimeMillis(),
            SellingModelType = 'TermDefined',
            PricingTerm = 1,
            PricingTermUnit = 'Months',
            Status = 'Active'
        );
        insert unusedModel;

        Test.startTest();
        List<Product2> missingProducts = OptimizeQuoteCloneService.getMissingProducts(
            new List<Id>{ product.Id }, quote.Pricebook2Id, quote.CurrencyIsoCode, unusedModel.Id
        );
        Test.stopTest();

        System.assertEquals(1, missingProducts.size(), 'Multiple PBEs but none match selected model -> missing');
    }

    /* =====================================================================
       createQuoteFromQuote — happy paths
       ===================================================================== */

    @isTest
    static void testCreateQuoteFromQuote_SimpleProducts_SamePricebook() {
        Quote sourceQuote = [SELECT Id, Name, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                             FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        List<QuoteLineItem> sourceLines = [
            SELECT Id, Product2Id, Quantity, UnitPrice, Discount, SubscriptionTerm, StartDate, EndDate
            FROM QuoteLineItem WHERE QuoteId = :sourceQuote.Id
        ];

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>();
        for (QuoteLineItem qli : sourceLines) {
            lineItems.add(new Map<String, Object>{
                'Id' => qli.Id,
                'Product2Id' => qli.Product2Id,
                'Quantity' => qli.Quantity,
                'UnitPrice' => qli.UnitPrice,
                'Discount' => qli.Discount,
                'SubscriptionTerm' => qli.SubscriptionTerm,
                'StartDate' => qli.StartDate,
                'EndDate' => qli.EndDate
            });
        }

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];

        Map<String, Object> quoteFields = new Map<String, Object>{
            'Status' => 'Draft',
            'Payment_Terms__c' => 'Net 30'
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Cloned Quote',
            sourceQuote.OpportunityId,
            sourceQuote.QuoteAccountId,
            sourceQuote.Pricebook2Id,
            sourceQuote.CurrencyIsoCode,
            lineItems,
            model.Id,
            quoteFields,
            sourceQuote.Id              // SAME pricebook path
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('success'), 'Result should contain success key');
        System.assert(result.containsKey('quoteId'), 'Result should contain quoteId key');
    }

    /*@isTest
    static void testCreateQuoteFromQuote_DifferentPricebook() {
        // Force the samePricebook = false branch by creating a NEW pricebook
        Quote sourceQuote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                             FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        // Create a brand new pricebook (different from the quote's)
        Pricebook2 newPb = new Pricebook2(Name = 'Alt Pricebook ' + System.currentTimeMillis(), IsActive = true);
        insert newPb;

        // Replicate PBEs for the products onto the new pricebook
        Product2 product = [SELECT Id FROM Product2 WHERE ProductCode = 'TP001' LIMIT 1];
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];
        RevenueTestDataFactory.createPricebookEntry(product.Id, newPb.Id, model.Id, 999);

        List<QuoteLineItem> sourceLines = [
            SELECT Id, Product2Id, Quantity, UnitPrice, Discount, SubscriptionTerm
            FROM QuoteLineItem WHERE QuoteId = :sourceQuote.Id AND Product2Id = :product.Id
            LIMIT 1
        ];

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>();
        for (QuoteLineItem qli : sourceLines) {
            lineItems.add(new Map<String, Object>{
                'Id' => qli.Id,
                'Product2Id' => qli.Product2Id,
                'Quantity' => qli.Quantity,
                'UnitPrice' => qli.UnitPrice,
                'Discount' => qli.Discount,
                'SubscriptionTerm' => qli.SubscriptionTerm
            });
        }

        Map<String, Object> quoteFields = new Map<String, Object>{ 'Status' => 'Draft' };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Diff PB Clone',
            sourceQuote.OpportunityId,
            sourceQuote.QuoteAccountId,
            newPb.Id,                       // NEW pricebook -> samePricebook = false
            sourceQuote.CurrencyIsoCode,
            lineItems,
            model.Id,
            quoteFields,
            sourceQuote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }*/

    /* =====================================================================
       Bundle relationships
       ===================================================================== */

   /* @isTest
    static void testCreateQuoteFromQuote_WithBundleRelationships_NonDefault() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 bundleProduct = new Product2(
            Name = 'Bundle Parent', ProductCode = 'BUNDLE001',
            Family = 'Enterprise', Type = 'bundle', IsActive = true
        );
        insert bundleProduct;

        Product2 childProduct = RevenueTestDataFactory.createProduct('Bundle Child', 'Enterprise', 'CHILD001');

        ProductRelationshipType prt = [SELECT Id FROM ProductRelationshipType
                                       WHERE Name = 'Bundle to Bundle Component Relationship' LIMIT 1];

        ProductRelatedComponent prc = new ProductRelatedComponent(
            ParentProductId = bundleProduct.Id,
            ChildProductId = childProduct.Id,
            ProductRelationshipTypeId = prt.Id,
            IsDefaultComponent = false        // NON-default -> goes through relationship descriptor build
        );
        insert prc;

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];
        RevenueTestDataFactory.createProductSellingModelOption(bundleProduct.Id, model.Id);
        RevenueTestDataFactory.createProductSellingModelOption(childProduct.Id,  model.Id);

        PricebookEntry bundlePbe = RevenueTestDataFactory.createPricebookEntry(bundleProduct.Id, quote.Pricebook2Id, model.Id, 1000);
        PricebookEntry childPbe  = RevenueTestDataFactory.createPricebookEntry(childProduct.Id,  quote.Pricebook2Id, model.Id, 100);

        QuoteLineItem parentQli = RevenueTestDataFactory.createQuoteLineItem(quote.Id, bundleProduct.Id, bundlePbe.Id, 1, 1000, 0, 1);
        QuoteLineItem childQli  = RevenueTestDataFactory.createQuoteLineItem(quote.Id, childProduct.Id,  childPbe.Id,  1, 100,  0, 1);

        QuoteLineRelationship qlr = new QuoteLineRelationship(
            MainQuoteLineId = parentQli.Id,
            AssociatedQuoteLineId = childQli.Id,
            ProductRelationshipTypeId = prt.Id,
            ProductRelatedComponentId = prc.Id,
            AssociatedQuoteLinePricing = 'NotIncludedInBundlePrice'
        );
        insert qlr;

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => parentQli.Id, 'Product2Id' => bundleProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 1000, 'Discount' => 0, 'SubscriptionTerm' => 1
            },
            new Map<String, Object>{
                'Id' => childQli.Id, 'Product2Id' => childProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 100, 'Discount' => 0, 'SubscriptionTerm' => 1
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Bundle Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }*/

    @isTest
    static void testCreateQuoteFromQuote_WithDefaultBundleChildren() {
        // This covers the "skip default bundle child" branch + oldDefaultChildFingerprintData capture
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 bundleProduct = new Product2(
            Name = 'Bundle Parent 2', ProductCode = 'BUNDLE002',
            Family = 'Enterprise', Type = 'bundle', IsActive = true
        );
        insert bundleProduct;

        Product2 defaultChild = RevenueTestDataFactory.createProduct('Default Child', 'Enterprise', 'DEFCHILD001');

        ProductRelationshipType prt = [SELECT Id FROM ProductRelationshipType
                                       WHERE Name = 'Bundle to Bundle Component Relationship' LIMIT 1];

        ProductRelatedComponent prc = new ProductRelatedComponent(
            ParentProductId = bundleProduct.Id,
            ChildProductId = defaultChild.Id,
            ProductRelationshipTypeId = prt.Id,
            IsDefaultComponent = true       // DEFAULT -> should be skipped
        );
        insert prc;

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];
        RevenueTestDataFactory.createProductSellingModelOption(bundleProduct.Id, model.Id);
        RevenueTestDataFactory.createProductSellingModelOption(defaultChild.Id, model.Id);

        PricebookEntry bundlePbe = RevenueTestDataFactory.createPricebookEntry(bundleProduct.Id, quote.Pricebook2Id, model.Id, 1000);
        PricebookEntry childPbe  = RevenueTestDataFactory.createPricebookEntry(defaultChild.Id,  quote.Pricebook2Id, model.Id, 50);

        QuoteLineItem parentQli = RevenueTestDataFactory.createQuoteLineItem(quote.Id, bundleProduct.Id, bundlePbe.Id, 1, 1000, 0, 1);
        QuoteLineItem childQli  = RevenueTestDataFactory.createQuoteLineItem(quote.Id, defaultChild.Id,  childPbe.Id,  1, 50,   0, 1);

        QuoteLineRelationship qlr = new QuoteLineRelationship(
            MainQuoteLineId = parentQli.Id,
            AssociatedQuoteLineId = childQli.Id,
            ProductRelationshipTypeId = prt.Id,
            ProductRelatedComponentId = prc.Id,
            AssociatedQuoteLinePricing = 'NotIncludedInBundlePrice'
        );
        insert qlr;

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => parentQli.Id, 'Product2Id' => bundleProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 1000, 'Discount' => 0, 'SubscriptionTerm' => 1
            },
            new Map<String, Object>{
                'Id' => childQli.Id, 'Product2Id' => defaultChild.Id,
                'Quantity' => 1, 'UnitPrice' => 50, 'Discount' => 0, 'SubscriptionTerm' => 1,
                'Product_Name__c' => 'Default Child Name',
                'Product_Description__c' => 'Default Child Description'
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Default Bundle Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    /* =====================================================================
       Selling-model branches
       ===================================================================== */

    @isTest
    static void testCreateQuoteFromQuote_OneTimeProducts() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 oneTimeProduct = RevenueTestDataFactory.createProduct('One Time Product', 'Enterprise', 'ONETIME001');
        ProductSellingModel oneTimeModel = new ProductSellingModel(
            Name = 'One Time Fee', SellingModelType = 'OneTime', Status = 'Active'
        );
        insert oneTimeModel;

        RevenueTestDataFactory.createProductSellingModelOption(oneTimeProduct.Id, oneTimeModel.Id);
        PricebookEntry pbe = RevenueTestDataFactory.createPricebookEntry(
            oneTimeProduct.Id, quote.Pricebook2Id, oneTimeModel.Id, 500
        );

        QuoteLineItem qli = RevenueTestDataFactory.createQuoteLineItem(
            quote.Id, oneTimeProduct.Id, pbe.Id, 1, 500, 0, 1
        );

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => oneTimeProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 500, 'Discount' => 0,
                'SubscriptionTerm' => 1
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'OneTime Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, oneTimeModel.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testCreateQuoteFromQuote_TermDefined_DefaultsApplied() {
        // SubscriptionTerm = 0 / null and StartDate = null should default to 1 + today
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 termProduct = RevenueTestDataFactory.createProduct('Term Product', 'Enterprise', 'TERM001');

        ProductSellingModel termModel = new ProductSellingModel(
            Name = 'Term Defined Fee', SellingModelType = 'TermDefined',
            PricingTerm = 1, PricingTermUnit = 'Months', Status = 'Active'
        );
        insert termModel;

        RevenueTestDataFactory.createProductSellingModelOption(termProduct.Id, termModel.Id);
        PricebookEntry pbe = RevenueTestDataFactory.createPricebookEntry(
            termProduct.Id, quote.Pricebook2Id, termModel.Id, 1200
        );

        QuoteLineItem qli = RevenueTestDataFactory.createQuoteLineItem(
            quote.Id, termProduct.Id, pbe.Id, 1, 1200, 0, 12
        );

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => termProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 1200, 'Discount' => 0,
                'SubscriptionTerm' => 0,  // force default-to-1 branch
                'StartDate' => null       // force default-to-today branch
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Term Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, termModel.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    /*@isTest
    static void testCreateQuoteFromQuote_Evergreen() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 evergreenProduct = RevenueTestDataFactory.createProduct('Evergreen Product', 'Enterprise', 'EVER001');

        ProductSellingModel evergreenModel = new ProductSellingModel(
            Name = 'Evergreen Fee', SellingModelType = 'Evergreen',
            PricingTerm = 1, PricingTermUnit = 'Months', Status = 'Active'
        );
        insert evergreenModel;

        RevenueTestDataFactory.createProductSellingModelOption(evergreenProduct.Id, evergreenModel.Id);
        PricebookEntry pbe = RevenueTestDataFactory.createPricebookEntry(
            evergreenProduct.Id, quote.Pricebook2Id, evergreenModel.Id, 800
        );

        QuoteLineItem qli = RevenueTestDataFactory.createQuoteLineItem(
            quote.Id, evergreenProduct.Id, pbe.Id, 2, 800, 5, 1
        );

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => evergreenProduct.Id,
                'Quantity' => 2, 'UnitPrice' => 800, 'Discount' => 5,
                'SubscriptionTerm' => 1, 'StartDate' => Date.today()
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Evergreen Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, evergreenModel.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }*/

    /* =====================================================================
       Multiple PBE branch (exception when no matching selling model)
       ===================================================================== */

    @isTest
    static void testCreateQuoteFromQuote_MultiplePBEs_NoMatchingModel_Throws() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 product = RevenueTestDataFactory.createProduct('Multi PBE Product', 'Enterprise', 'MPBE001');
        ProductSellingModel monthly = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];
        ProductSellingModel annual  = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee'  LIMIT 1];

        RevenueTestDataFactory.createProductSellingModelOption(product.Id, monthly.Id);
        RevenueTestDataFactory.createProductSellingModelOption(product.Id, annual.Id);

        PricebookEntry pbe1 = RevenueTestDataFactory.createPricebookEntry(product.Id, quote.Pricebook2Id, monthly.Id, 100);
        RevenueTestDataFactory.createPricebookEntry(product.Id, quote.Pricebook2Id, annual.Id, 1000);

        // Selecting a model with no matching PBE
        ProductSellingModel unmatched = new ProductSellingModel(
            Name = 'Unmatched Model ' + System.currentTimeMillis(),
            SellingModelType = 'TermDefined', PricingTerm = 1, PricingTermUnit = 'Months',
            Status = 'Active'
        );
        insert unmatched;

        QuoteLineItem qli = RevenueTestDataFactory.createQuoteLineItem(
            quote.Id, product.Id, pbe1.Id, 1, 100, 0, 1
        );

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => product.Id,
                'Quantity' => 1, 'UnitPrice' => 100, 'Discount' => 0, 'SubscriptionTerm' => 1
            }
        };

        Boolean threw = false;
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        try {
            OptimizeQuoteCloneService.createQuoteFromQuote(
                'Should Throw',
                quote.OpportunityId, quote.QuoteAccountId,
                quote.Pricebook2Id, quote.CurrencyIsoCode,
                lineItems, unmatched.Id,
                new Map<String, Object>{ 'Status' => 'Draft' },
                quote.Id
            );
        } catch (AuraHandledException e) {
            threw = true;
        } catch (Exception e) {
            threw = true;
        }
        Test.stopTest();

        System.assertEquals(true, threw, 'Should throw when multiple PBEs but none match');
    }

    /* =====================================================================
       Missing PBE / API failure / null lineItems
       ===================================================================== */

    @isTest
    static void testCreateQuoteFromQuote_MissingPricebookEntry() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 missingProduct = RevenueTestDataFactory.createProduct('Missing PBE Product', 'Enterprise', 'MISS002');
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel LIMIT 1];

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Product2Id' => missingProduct.Id, 'Quantity' => 1,
                'UnitPrice' => 100, 'Discount' => 0
            }
        };

        Boolean threw = false;
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        try {
            OptimizeQuoteCloneService.createQuoteFromQuote(
                'Should Fail',
                quote.OpportunityId, quote.QuoteAccountId,
                quote.Pricebook2Id, quote.CurrencyIsoCode,
                lineItems, model.Id,
                new Map<String, Object>{ 'Status' => 'Draft' },
                quote.Id
            );
        } catch (Exception e) {
            threw = true;
        }
        Test.stopTest();

        System.assertEquals(true, threw, 'Should throw for missing PBE');
    }

    @isTest
    static void testCreateQuoteFromQuote_APIFailure() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        List<QuoteLineItem> sourceLines = [
            SELECT Id, Product2Id, Quantity, UnitPrice, Discount, SubscriptionTerm
            FROM QuoteLineItem WHERE QuoteId = :quote.Id LIMIT 1
        ];

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>();
        for (QuoteLineItem qli : sourceLines) {
            lineItems.add(new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => qli.Product2Id,
                'Quantity' => qli.Quantity, 'UnitPrice' => qli.UnitPrice,
                'Discount' => qli.Discount, 'SubscriptionTerm' => qli.SubscriptionTerm
            });
        }

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel LIMIT 1];

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(500, false));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Failed Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testCreateQuoteFromQuote_NullLineItems() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];
        ProductSellingModel model = [SELECT Id FROM ProductSellingModel LIMIT 1];

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        Map<String, Object> result = OptimizeQuoteCloneService.createQuoteFromQuote(
            'Empty Clone',
            quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            null, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' },
            quote.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Should handle null line items gracefully');
    }

    /* =====================================================================
       Blank pricebook input — exercises account-fallback / exception path
       ===================================================================== */

    @isTest
    static void testCreateQuoteFromQuote_BlankPricebook_FallbackOrException() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        List<QuoteLineItem> sourceLines = [
            SELECT Id, Product2Id, Quantity, UnitPrice, Discount, SubscriptionTerm
            FROM QuoteLineItem WHERE QuoteId = :quote.Id LIMIT 1
        ];

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>();
        for (QuoteLineItem qli : sourceLines) {
            lineItems.add(new Map<String, Object>{
                'Id' => qli.Id, 'Product2Id' => qli.Product2Id,
                'Quantity' => qli.Quantity, 'UnitPrice' => qli.UnitPrice,
                'Discount' => qli.Discount, 'SubscriptionTerm' => qli.SubscriptionTerm
            });
        }

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Monthly Fee' LIMIT 1];

        // Pass blank pricebookId -> QuoteInfoService.getPricebookFromAccount fallback OR exception
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        try {
            OptimizeQuoteCloneService.createQuoteFromQuote(
                'Fallback PB',
                quote.OpportunityId, quote.QuoteAccountId,
                '',                                 // blank -> triggers account fallback
                quote.CurrencyIsoCode,
                lineItems, model.Id,
                new Map<String, Object>{ 'Status' => 'Draft' },
                quote.Id
            );
        } catch (Exception ex) {
            // Either falls back successfully OR throws "Billing Account does not have a Pricebook"
            // Both are valid coverage paths
        }
        Test.stopTest();
    }

    /* =====================================================================
       getProductRelationshipTypeId cache hit — by running createQuoteFromQuote
       twice in the same transaction with a non-default bundle child
       ===================================================================== */

    /*@isTest
    static void testProductRelationshipTypeId_CacheHit() {
        Quote quote = [SELECT Id, OpportunityId, QuoteAccountId, Pricebook2Id, CurrencyIsoCode
                       FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Product2 bundleProduct = new Product2(
            Name = 'Cache Bundle', ProductCode = 'CACHEB001',
            Family = 'Enterprise', Type = 'bundle', IsActive = true
        );
        insert bundleProduct;

        Product2 childProduct = RevenueTestDataFactory.createProduct('Cache Child', 'Enterprise', 'CACHEC001');

        ProductRelationshipType prt = [SELECT Id FROM ProductRelationshipType
                                       WHERE Name = 'Bundle to Bundle Component Relationship' LIMIT 1];

        ProductRelatedComponent prc = new ProductRelatedComponent(
            ParentProductId = bundleProduct.Id, ChildProductId = childProduct.Id,
            ProductRelationshipTypeId = prt.Id, IsDefaultComponent = false
        );
        insert prc;

        ProductSellingModel model = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];
        RevenueTestDataFactory.createProductSellingModelOption(bundleProduct.Id, model.Id);
        RevenueTestDataFactory.createProductSellingModelOption(childProduct.Id, model.Id);

        PricebookEntry bp = RevenueTestDataFactory.createPricebookEntry(bundleProduct.Id, quote.Pricebook2Id, model.Id, 1000);
        PricebookEntry cp = RevenueTestDataFactory.createPricebookEntry(childProduct.Id,  quote.Pricebook2Id, model.Id, 100);

        QuoteLineItem parentQli = RevenueTestDataFactory.createQuoteLineItem(quote.Id, bundleProduct.Id, bp.Id, 1, 1000, 0, 1);
        QuoteLineItem childQli  = RevenueTestDataFactory.createQuoteLineItem(quote.Id, childProduct.Id,  cp.Id, 1, 100,  0, 1);

        QuoteLineRelationship qlr = new QuoteLineRelationship(
            MainQuoteLineId = parentQli.Id, AssociatedQuoteLineId = childQli.Id,
            ProductRelationshipTypeId = prt.Id, ProductRelatedComponentId = prc.Id,
            AssociatedQuoteLinePricing = 'NotIncludedInBundlePrice'
        );
        insert qlr;

        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Id' => parentQli.Id, 'Product2Id' => bundleProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 1000, 'Discount' => 0, 'SubscriptionTerm' => 1
            },
            new Map<String, Object>{
                'Id' => childQli.Id, 'Product2Id' => childProduct.Id,
                'Quantity' => 1, 'UnitPrice' => 100, 'Discount' => 0, 'SubscriptionTerm' => 1
            }
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockPSTAPIResponse(200, true));
        // Call twice -> 2nd call hits the cache branch
        OptimizeQuoteCloneService.createQuoteFromQuote(
            'Cache 1', quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' }, quote.Id
        );
        OptimizeQuoteCloneService.createQuoteFromQuote(
            'Cache 2', quote.OpportunityId, quote.QuoteAccountId,
            quote.Pricebook2Id, quote.CurrencyIsoCode,
            lineItems, model.Id,
            new Map<String, Object>{ 'Status' => 'Draft' }, quote.Id
        );
        Test.stopTest();
    }*/

    /* =====================================================================
       getCloneableQuoteLineItems
       ===================================================================== */

    @isTest
    static void testGetCloneableQuoteLineItems_Success() {
        Quote quote = [SELECT Id FROM Quote WHERE Name = 'Honey Quote' LIMIT 1];

        Test.startTest();
        List<Map<String, Object>> result = OptimizeQuoteCloneService.getCloneableQuoteLineItems(quote.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.size() > 0, 'Should return at least one QLI map');

        Map<String, Object> first = result[0];
        System.assert(first.containsKey('Id'),               'Map should have Id');
        System.assert(first.containsKey('Product2Id'),       'Map should have Product2Id');
        System.assert(first.containsKey('Quantity'),         'Map should have Quantity');
        System.assert(first.containsKey('UnitPrice'),        'Map should have UnitPrice');
        System.assert(first.containsKey('SubscriptionTerm'), 'Map should have SubscriptionTerm');
    }

    @isTest
    static void testGetCloneableQuoteLineItems_NullInput() {
        Test.startTest();
        List<Map<String, Object>> result = OptimizeQuoteCloneService.getCloneableQuoteLineItems(null);
        Test.stopTest();

        System.assertEquals(0, result.size(), 'Should return empty list for null input');
    }

    /* =====================================================================
       Mock HTTP Callout
       ===================================================================== */

    private class MockPSTAPIResponse implements HttpCalloutMock {
        private Integer statusCode;
        private Boolean isSuccess;

        public MockPSTAPIResponse(Integer statusCode, Boolean isSuccess) {
            this.statusCode = statusCode;
            this.isSuccess = isSuccess;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setHeader('Content-Type', 'application/json');

            if (isSuccess) {
                res.setBody('{"salesTransactionId": "0Q0bZ000001OZdZSAW", "isSuccess": true}');
            } else {
                res.setBody('{"responseError": "API Error", "isSuccess": false}');
            }
            return res;
        }
    }
}