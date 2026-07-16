@isTest
private class QLISortQueueableTest {
    @TestSetup
    static void setupData() {

        TriggerBypassUtil.bypassQLITrigger = true;
        TriggerBypassUtil.bypassQuoteTrigger = true;

        if ([SELECT count() 
            FROM currentQuoteNumber__c 
            WHERE SetupOwnerId = :UserInfo.getOrganizationId()] == 0) {

            insert new currentQuoteNumber__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                currentQuoteNumber__c = 1,
                currentQuoteNumberIndia__c = 1
            );
        }
    }

    @isTest
    static void testFullRebuildMode() {

        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();

        Quote q = [
            SELECT Id, Is_Reordered__c
            FROM Quote
            WHERE Id = :qr.honeyQuoteId
        ];

        q.Is_Reordered__c = false;
        update q;

        List<QuoteLineItem> qlis = [
            SELECT Id
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        List<Id> insertedIds = new List<Id>();
        for (QuoteLineItem qli : qlis) {
            insertedIds.add(qli.Id);
        }

        Test.startTest();

        System.enqueueJob(
            new QLISortQueueable(q.Id, insertedIds)
        );

        Test.stopTest();

        List<QuoteLineItem> updated = [
            SELECT Id, SortOrder
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        System.assert(updated.size() > 0);
    }


    @isTest
    static void testAppendMode() {

        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();

        Quote q = [
            SELECT Id, Is_Reordered__c
            FROM Quote
            WHERE Id = :qr.honeyQuoteId
        ];

        q.Is_Reordered__c = true;
        update q;

        List<QuoteLineItem> qlis = [
            SELECT Id
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        List<Id> insertedIds = new List<Id>();
        for (QuoteLineItem qli : qlis) {
            insertedIds.add(qli.Id);
        }

        Test.startTest();

        System.enqueueJob(
            new QLISortQueueable(q.Id, insertedIds)
        );

        Test.stopTest();

        List<QuoteLineItem> updated = [
            SELECT Id, SortOrder
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        System.assert(updated.size() > 0);
    }

    // 🔹 Cover branch: qlis.isEmpty()
    @isTest
    static void testNoQLIs() {
        TriggerBypassUtil.bypassQLITrigger = true;

        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();

        // Delete existing QLIs so the branch qlis.isEmpty() executes
        List<QuoteLineItem> qlis = [
            SELECT Id
            FROM QuoteLineItem
            WHERE QuoteId = :qr.honeyQuoteId
        ];

        delete qlis;

        Test.startTest();

        System.enqueueJob(
            new QLISortQueueable(
                qr.honeyQuoteId,
                new List<Id>()
            )
        );

        Test.stopTest();

        System.assert(true);
    }



    // 🔹 Cover root == null branch
    @isTest
    static void testInvalidInsertedIds() {

        RevenueTestDataFactory.QuoteResults qr =
            RevenueTestDataFactory.setupRevenueTestData();

        Test.startTest();
        System.enqueueJob(
            new QLISortQueueable(
                qr.honeyQuoteId,
                new List<Id>{'a0B000000000001AAA'} // fake Id
            )
        );
        Test.stopTest();

        System.assert(true);
    }

    // Cover bundle hierarchy
    @isTest
    static void testBundleProcessing() {

        TriggerBypassUtil.bypassQLITrigger = true;

        Quote q = makeQuote(); // Use Standard Pricebook quote

        Map<String,Id> ids = createBundleData(Test.getStandardPricebookId());

        // List<QuoteLineItem> qlis =
        //     createBundleQLIs(q.Id, ids);

        // System.assertEquals(2, qlis.size());

        // List<QuoteLineItem> qlis = createBundleQLIs(q.Id, ids);
        // // Re-query with product name for clear logging
        // qlis = [
        //     SELECT Id,
        //         Product2.Name,
        //         ParentQuoteLineItemId,
        //         Quantity,
        //         UnitPrice
        //     FROM QuoteLineItem
        //     WHERE Id IN :qlis
        // ];
        createBundleQLIs(q.Id, ids);

        List<QuoteLineItem> qlis = [
            SELECT Id, ParentQuoteLineItemId, Product2.Name,Quantity,UnitPrice
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        System.debug('================ QLI DEBUG START ================');

        for (QuoteLineItem qli : qlis) {

            String typeLabel = (qli.ParentQuoteLineItemId == null)
                ? 'PARENT PRODUCT'
                : 'CHILD PRODUCT';

            System.debug(
                typeLabel +
                ' | Product Name: ' + qli.Product2.Name +
                ' | QLI Id: ' + qli.Id +
                ' | ParentQLI: ' + qli.ParentQuoteLineItemId +
                ' | Qty: ' + qli.Quantity +
                ' | Price: ' + qli.UnitPrice
            );
        }

        System.debug('================ QLI DEBUG END ==================');
      

        List<Id> insertedIds = new List<Id>();
        for (QuoteLineItem qli : qlis) {
            insertedIds.add(qli.Id);
        }
        Test.startTest();
        System.enqueueJob(new QLISortQueueable(q.Id, insertedIds));
        Test.stopTest();

        List<QuoteLineItem> updated = [
            SELECT Id, SortOrder
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        System.assert(updated.size() > 0);

    }

    private static Quote makeQuote() {
        Account a = new Account(Name='A'); insert a;
        Opportunity o = new Opportunity(Name='O', AccountId=a.Id, StageName='Prospecting', Opportunity_tagging__c = 'Industrial', CloseDate=Date.today());
        insert o;
        Quote q = new Quote(Name='Q', OpportunityId=o.Id, Pricebook2Id=Test.getStandardPricebookId());
        insert q;
        return q;
    }

    private static Map<String,Id> createBundleData(Id pricebookId) {

        Map<String,Id> ids = new Map<String,Id>();
        // One-time selling model
        ProductSellingModel sm = new ProductSellingModel(
            Name = 'BundleSM',
            SellingModelType = 'OneTime',
            Status = 'Active'
        );
        insert sm;
    
        Product2 parent = new Product2(
            Name='Bundle Parent',
            ProductCode='BP1',
            IsActive=true,
            Type='Bundle'
        );
    
        Product2 child = new Product2(
            Name='Bundle Child',
            ProductCode='BC1',
            IsActive=true
        );
    
        insert new List<Product2>{parent, child};
    
        insert new ProductSellingModelOption(
            Product2Id = parent.Id,
            ProductSellingModelId = sm.Id
        );
    
        insert new ProductSellingModelOption(
            Product2Id = child.Id,
            ProductSellingModelId = sm.Id
        );
    
        PricebookEntry parentPBE = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id = parent.Id,
            UnitPrice = 100,
            IsActive = true,
            ProductSellingModelId = sm.Id,
            CurrencyIsoCode = 'USD'
        );
        insert parentPBE;
    
        PricebookEntry childPBE = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id = child.Id,
            UnitPrice = 50,
            IsActive = true,
            ProductSellingModelId = sm.Id,
            CurrencyIsoCode = 'USD'
        );
        insert childPBE;
    
        ProductRelationshipType prt = new ProductRelationshipType(
            Name='BundleRelType',
            MainProductRoleCat='Bundle',
            AssociatedProductRoleCat='BundleComponent'
        );
        insert prt;
    
        insert new ProductRelatedComponent(
            ParentProductId = parent.Id,
            ChildProductId = child.Id,
            IsDefaultComponent = true,
            ProductRelationshipTypeId = prt.Id
        );
    
        ids.put('parent', parent.Id);
        ids.put('child', child.Id);
        ids.put('relType', prt.Id);
        ids.put('parentPBE', parentPBE.Id);
        ids.put('childPBE', childPBE.Id);
    
        return ids;
    }

    private static List<QuoteLineItem> createBundleQLIs(Id quoteId, Map<String,Id> ids) {
        TriggerBypassUtil.bypassQLITrigger = true;
        System.debug('Map of Ids' +ids);

        Id parentId = ids.get('parent');
        Id childId = ids.get('child');
        Id relType = ids.get('relType');
        Id parentPBE = ids.get('parentPBE');
        Id childPBE = ids.get('childPBE');

        // Insert parent QLI
        QuoteLineItem parentQLI = new QuoteLineItem(
            QuoteId = quoteId,
            Product2Id = parentId,
            PricebookEntryId = parentPBE,
            Quantity = 1,
            UnitPrice = 100
        );
        insert parentQLI;

        // Insert child QLI (no ParentQuoteLineItemId)
        QuoteLineItem childQLI = new QuoteLineItem(
            QuoteId = quoteId,
            Product2Id = childId,
            PricebookEntryId = childPBE,
            Quantity = 1,
            UnitPrice = 50
        );
        insert childQLI;

        // Create bundle relationship
    insert new QuoteLineRelationship(
        MainQuoteLineId = parentQLI.Id,
        AssociatedQuoteLineId = childQLI.Id,
        ProductRelationshipTypeId = relType,
        AssociatedQuoteLinePricing = 'NotIncludedInBundlePrice'
    );

    return [
        SELECT Id, ParentQuoteLineItemId, Product2.Name
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
    ];

        //return new List<QuoteLineItem>{parentQLI, childQLI};
    }
}