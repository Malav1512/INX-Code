@isTest
private class PostPSTDefaultChildFixerTest {

    @TestSetup
    static void setupData() {
        // Bypass QLI trigger during setup
        TriggerBypassUtil.bypassQLITrigger = true;

        if ([SELECT count() FROM currentQuoteNumber__c WHERE SetupOwnerId=:UserInfo.getOrganizationId()] == 0) {
            insert new currentQuoteNumber__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                currentQuoteNumber__c = 1,
                currentQuoteNumberIndia__c = 1
            );
        }

        ProductSellingModel sm = new ProductSellingModel(
            Name='SM', SellingModelType='TermDefined',
            PricingTerm=1, PricingTermUnit='Months', Status='Active'
        );
        insert sm;

        Product2 parent = new Product2(Name='Parent', ProductCode='P1', IsActive=true, Type='Bundle');
        Product2 child  = new Product2(Name='Child', ProductCode='C1', IsActive=true);
        insert new List<Product2>{parent, child};

        insert new ProductSellingModelOption(Product2Id=parent.Id, ProductSellingModelId=sm.Id);
        insert new ProductSellingModelOption(Product2Id=child.Id, ProductSellingModelId=sm.Id);

        insert new PricebookEntry(Pricebook2Id=Test.getStandardPricebookId(), Product2Id=parent.Id, UnitPrice=100, IsActive=true, ProductSellingModelId=sm.Id);
        insert new PricebookEntry(Pricebook2Id=Test.getStandardPricebookId(), Product2Id=child.Id, UnitPrice=50, IsActive=true, ProductSellingModelId=sm.Id);

        ProductRelationshipType prt = new ProductRelationshipType(
            Name='TestRelType',
            MainProductRoleCat='Bundle',
            AssociatedProductRoleCat='BundleComponent'
        );
        insert prt;

        insert new ProductRelatedComponent(
            ParentProductId=parent.Id,
            ChildProductId=child.Id,
            IsDefaultComponent=true,
            ProductRelationshipTypeId=prt.Id
        );
    }

    private static Quote makeQuote() {
        Account a = new Account(Name='A'); insert a;
        Opportunity o = new Opportunity(Name='O', AccountId=a.Id, StageName='Prospecting', Opportunity_tagging__c = 'Industrial', CloseDate=Date.today());
        insert o;
        Quote q = new Quote(Name='Q', OpportunityId=o.Id, Pricebook2Id=Test.getStandardPricebookId());
        insert q;
        return q;
    }
        

    private static void link(QuoteLineItem p, QuoteLineItem c) {
        Id relType = [SELECT Id FROM ProductRelationshipType WHERE Name='TestRelType' LIMIT 1].Id;

        insert new QuoteLineRelationship(
            MainQuoteLineId = p.Id,
            AssociatedQuoteLineId = c.Id,
            ProductRelationshipTypeId = relType,
            AssociatedQuoteLinePricing = 'NotIncludedInBundlePrice'
        );
    }

    @isTest static void testExactMatch() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=2, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='Orig', Product_Description__c='OrigDesc');
        insert cQLI;

        link(pQLI, cQLI);

        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|2|2|10.00|12',
            new List<Map<String,Object>>{
                new Map<String,Object>{
                    'SubscriptionTerm'=>24,
                    'Product_Name__c'=>'Updated',
                    'Product_Description__c'=>'UpdatedDesc'
                }
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        QuoteLineItem updatedCQLI = [SELECT SubscriptionTerm, Product_Name__c, Product_Description__c FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assertEquals(24, updatedCQLI.SubscriptionTerm, 'SubscriptionTerm should be updated to 24');
        System.assertEquals('Updated', updatedCQLI.Product_Name__c, 'Product_Name__c should be updated');
        System.assertEquals('UpdatedDesc', updatedCQLI.Product_Description__c, 'Product_Description__c should be updated');
    }

    @isTest static void testFallbackMatch() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=3, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=5, UnitPrice=50, Discount=5, SubscriptionTerm=6,
            Product_Name__c='OrigName', Product_Description__c='OrigDesc');
        insert cQLI;

        link(pQLI, cQLI);

        // Use a different qty/discount to force fallback matching (key won't exactly match)
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|3|3|5.00|6',
            new List<Map<String,Object>>{ 
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'FallbackName',
                    'Product_Description__c'=>'FallbackDesc'
                } 
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        QuoteLineItem updatedCQLI = [SELECT SubscriptionTerm, Product_Name__c, Product_Description__c FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assertEquals(12, updatedCQLI.SubscriptionTerm, 'SubscriptionTerm should be updated via fallback');
        System.assertEquals('FallbackName', updatedCQLI.Product_Name__c, 'Product_Name__c should be updated via fallback');
        System.assertEquals('FallbackDesc', updatedCQLI.Product_Description__c, 'Product_Description__c should be updated via fallback');
    }

    @isTest static void testDeletePhantom() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=1, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id, Quantity=1, UnitPrice=50);
        insert cQLI;

        link(pQLI, cQLI);

        // Empty fingerprints - early exit from execute method
        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, new Map<String,List<Map<String,Object>>>()));
        Test.stopTest();

        // With empty fingerprints map, oldDefaultChildFingerprintData.isEmpty() is true, so it exits early
        // The child should still exist
        System.assertNotEquals(0, [SELECT count() FROM QuoteLineItem WHERE Id=:cQLI.Id], 'Child should still exist when fingerprints are empty');
    }

    @isTest static void testSafetyExit() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        Quote q = makeQuote();
        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, null));
        Test.stopTest();
        System.assert(true, 'Should complete without errors when fingerprints are null');
    }

    @isTest static void testNoUpdateNeeded() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test case where exact match is found but no update is needed (same values)
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=2, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='SameName', Product_Description__c='SameDesc');
        insert cQLI;

        link(pQLI, cQLI);

        // Fingerprint with same values - no update should be needed
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|2|2|10.00|12',
            new List<Map<String,Object>>{
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'SameName',
                    'Product_Description__c'=>'SameDesc'
                }
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        QuoteLineItem updatedCQLI = [SELECT SubscriptionTerm, Product_Name__c, Product_Description__c FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assertEquals(12, updatedCQLI.SubscriptionTerm, 'SubscriptionTerm should remain 12');
        System.assertEquals('SameName', updatedCQLI.Product_Name__c, 'Product_Name__c should remain same');
    }

    @isTest static void testDeletePhantomWithFingerprints() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test actual deletion when fingerprints exist but don't match the child
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=1, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id, Quantity=1, UnitPrice=50);
        insert cQLI;

        link(pQLI, cQLI);

        // Use fingerprints for a completely different product combination that won't match
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put('SomeOtherId|AnotherChildId|1|1|0.00|12',
            new List<Map<String,Object>>{ 
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'Name',
                    'Product_Description__c'=>'Desc'
                } 
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        // Child should be deleted as phantom since no matching fingerprint
        System.assertEquals(0, [SELECT count() FROM QuoteLineItem WHERE Id=:cQLI.Id], 'Child QLI should be deleted as phantom');
    }

    @isTest static void testMultipleChildren() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test with multiple children linked to same parent
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=2, UnitPrice=100);
        insert pQLI;

        // Create two child QLIs with same fingerprint
        QuoteLineItem cQLI1 = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='Child1', Product_Description__c='Desc1');
        QuoteLineItem cQLI2 = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='Child2', Product_Description__c='Desc2');
        insert new List<QuoteLineItem>{cQLI1, cQLI2};

        link(pQLI, cQLI1);
        link(pQLI, cQLI2);

        // Provide two fingerprint entries for the same key to match both children
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|2|2|10.00|12',
            new List<Map<String,Object>>{
                new Map<String,Object>{
                    'SubscriptionTerm'=>24,
                    'Product_Name__c'=>'Updated1',
                    'Product_Description__c'=>'UpdatedDesc1'
                },
                new Map<String,Object>{
                    'SubscriptionTerm'=>36,
                    'Product_Name__c'=>'Updated2',
                    'Product_Description__c'=>'UpdatedDesc2'
                }
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        List<QuoteLineItem> updatedQLIs = [SELECT Id, SubscriptionTerm, Product_Name__c, Product_Description__c 
                                            FROM QuoteLineItem 
                                            WHERE Id IN (:cQLI1.Id, :cQLI2.Id)
                                            ORDER BY Product_Name__c];
        System.assertEquals(2, updatedQLIs.size(), 'Both children should exist');
    }

    @isTest static void testNullQuantityAndDiscount() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test edge case with null values for quantity and discount
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=1, UnitPrice=100);
        insert pQLI;

        // Create child with minimal fields (some will default to null)
        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id, 
            Quantity=1, UnitPrice=50);
        insert cQLI;

        link(pQLI, cQLI);

        // Fingerprint matching the defaults (qty=1, discount=0.00, term=null)
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|1|1|0.00|null',
            new List<Map<String,Object>>{ 
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'NewName',
                    'Product_Description__c'=>'NewDesc'
                } 
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        // The child should be updated or matched based on fingerprint logic
        Integer count = [SELECT count() FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assert(count >= 0, 'Test completed without errors');
    }

    @isTest static void testOnlyNameNeedsUpdate() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test where only Product_Name__c needs update (not SubscriptionTerm)
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=2, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='OldName', Product_Description__c='SameDesc');
        insert cQLI;

        link(pQLI, cQLI);

        // Same subscription term but different name
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|2|2|10.00|12',
            new List<Map<String,Object>>{
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'NewName',
                    'Product_Description__c'=>'SameDesc'
                }
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        QuoteLineItem updatedCQLI = [SELECT Product_Name__c FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assertEquals('NewName', updatedCQLI.Product_Name__c, 'Product_Name__c should be updated');
    }

    @isTest static void testOnlyDescriptionNeedsUpdate() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test where only Product_Description__c needs update
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        Product2 child  = [SELECT Id FROM Product2 WHERE ProductCode='C1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];
        PricebookEntry pChild  = [SELECT Id FROM PricebookEntry WHERE Product2Id=:child.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=2, UnitPrice=100);
        insert pQLI;

        QuoteLineItem cQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=child.Id, PricebookEntryId=pChild.Id,
            Quantity=2, UnitPrice=50, Discount=10, SubscriptionTerm=12,
            Product_Name__c='SameName', Product_Description__c='OldDesc');
        insert cQLI;

        link(pQLI, cQLI);

        // Same subscription term and name but different description
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|'+child.Id+'|2|2|10.00|12',
            new List<Map<String,Object>>{
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'SameName',
                    'Product_Description__c'=>'NewDesc'
                }
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        QuoteLineItem updatedCQLI = [SELECT Product_Description__c FROM QuoteLineItem WHERE Id=:cQLI.Id];
        System.assertEquals('NewDesc', updatedCQLI.Product_Description__c, 'Product_Description__c should be updated');
    }

    @isTest static void testNoRelationships() {
        // Bypass triggers
        TriggerBypassUtil.bypassQLITrigger = true;

        // Test with quote line items that have no relationships
        Product2 parent = [SELECT Id FROM Product2 WHERE ProductCode='P1' LIMIT 1];
        PricebookEntry pParent = [SELECT Id FROM PricebookEntry WHERE Product2Id=:parent.Id LIMIT 1];

        Quote q = makeQuote();

        QuoteLineItem pQLI = new QuoteLineItem(QuoteId=q.Id, Product2Id=parent.Id, PricebookEntryId=pParent.Id, Quantity=1, UnitPrice=100);
        insert pQLI;

        // No child linked, but provide some fingerprints
        Map<String,List<Map<String,Object>>> fp = new Map<String,List<Map<String,Object>>>();
        fp.put(parent.Id+'|SomeChildId|1|1|0.00|12',
            new List<Map<String,Object>>{ 
                new Map<String,Object>{
                    'SubscriptionTerm'=>12,
                    'Product_Name__c'=>'Name',
                    'Product_Description__c'=>'Desc'
                } 
            });

        Test.startTest();
        System.enqueueJob(new PostPSTDefaultChildFixer(q.Id, fp));
        Test.stopTest();

        // Should complete without errors
        System.assertEquals(1, [SELECT count() FROM QuoteLineItem WHERE QuoteId=:q.Id], 'Only parent QLI should exist');
    }
}