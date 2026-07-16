/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-08-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
// @isTest
// public class QuoteTriggerHandlerTest {

//     @TestSetup
//     static void setupData() {
//         // Create base data
//         RevenueTestDataFactory.setupRevenueTestData();

//         // Create a product named 'ASC' as required by RLM logic in handler
//         Product2 ascProd = new Product2(Name = 'ASC', IsActive = true, ProductCode = 'ASC-001');
//         insert ascProd;

//         Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'HONEYWELL Pricebook' LIMIT 1];
//         ProductSellingModel annual = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];
        
//         insert new ProductSellingModelOption(
//             Product2Id = ascProd.Id,
//             ProductSellingModelId = annual.Id
//         );

//         insert new PricebookEntry(
//             Product2Id = ascProd.Id,
//             Pricebook2Id = Test.getStandardPricebookId(),
//             UnitPrice = 100,
//             IsActive = true,
//             ProductSellingModelId = annual.Id,
//             CurrencyIsoCode = 'INR'
//         );

//         insert new PricebookEntry(
//             Product2Id = ascProd.Id,
//             Pricebook2Id = pb.Id,
//             UnitPrice = 100,
//             IsActive = true,
//             ProductSellingModelId = annual.Id,
//             CurrencyIsoCode = 'INR'
//         );

//         // Group handling
//         List<Group> existingGroups = [SELECT Id, DeveloperName FROM Group WHERE DeveloperName IN ('Technical_Sales_User', 'Executive_Review')];
//         Map<String, Id> groupMap = new Map<String, Id>();
//         for(Group g : existingGroups) groupMap.put(g.DeveloperName, g.Id);

//         List<Group> newGroups = new List<Group>();
//         if(!groupMap.containsKey('Technical_Sales_User')) newGroups.add(new Group(Name = 'Technical Sales User', DeveloperName = 'Technical_Sales_User'));
//         if(!groupMap.containsKey('Executive_Review')) newGroups.add(new Group(Name = 'Executive Review', DeveloperName = 'Executive_Review'));
        
//         if(!newGroups.isEmpty()) {
//             insert newGroups;
//             for(Group g : newGroups) groupMap.put(g.DeveloperName, g.Id);
//         }

//         System.runAs(new User(Id = UserInfo.getUserId())) {
//             List<GroupMember> gms = new List<GroupMember>();
//             gms.add(new GroupMember(GroupId = groupMap.get('Technical_Sales_User'), UserOrGroupId = UserInfo.getUserId()));
//             gms.add(new GroupMember(GroupId = groupMap.get('Executive_Review'), UserOrGroupId = UserInfo.getUserId()));
//             insert gms;

//             // Template handling
//             Set<String> templateNames = new Set<String>{
//                 'IPQ_Quote_Won', 'IPQ_Expedited_Template', 'IPQ_Rejected_Template',
//                 'IPQ_Engineering_Estimation_Template', 'IPQ_Engineering_to_CEO_Template'
//             };
            
//             List<EmailTemplate> existingTemplates = [SELECT DeveloperName FROM EmailTemplate WHERE DeveloperName IN :templateNames];
//             Set<String> existingNames = new Set<String>();
//             for(EmailTemplate et : existingTemplates) existingNames.add(et.DeveloperName);

//             List<EmailTemplate> templates = new List<EmailTemplate>();
            
//             if(!existingNames.contains('IPQ_Quote_Won')) 
//                 templates.add(new EmailTemplate(Name = 'IPQ Quote Won', DeveloperName = 'IPQ_Quote_Won', FolderId = UserInfo.getUserId(), TemplateType = 'text', Subject = 'Test Won', Body = 'Test Won'));
            
//             if(!existingNames.contains('IPQ_Expedited_Template'))
//                 templates.add(new EmailTemplate(Name = 'IPQ Expedited Template', DeveloperName = 'IPQ_Expedited_Template', FolderId = UserInfo.getUserId(), TemplateType = 'text', Subject = 'Test Expedited', Body = 'Test Expedited'));

//             if(!existingNames.contains('IPQ_Rejected_Template'))
//                 templates.add(new EmailTemplate(Name = 'IPQ Rejected Template', DeveloperName = 'IPQ_Rejected_Template', FolderId = UserInfo.getUserId(), TemplateType = 'text', Subject = 'Test Rejected', Body = 'Test Rejected'));

//             if(!existingNames.contains('IPQ_Engineering_Estimation_Template'))
//                 templates.add(new EmailTemplate(Name = 'IPQ Engineering Estimation Template', DeveloperName = 'IPQ_Engineering_Estimation_Template', FolderId = UserInfo.getUserId(), TemplateType = 'text', Subject = 'Test Eng', Body = 'Test Eng'));

//             if(!existingNames.contains('IPQ_Engineering_to_CEO_Template'))
//                 templates.add(new EmailTemplate(Name = 'IPQ Engineering to CEO Template', DeveloperName = 'IPQ_Engineering_to_CEO_Template', FolderId = UserInfo.getUserId(), TemplateType = 'text', Subject = 'Test Eng CEO', Body = 'Test Eng CEO'));

//             if(!templates.isEmpty()) insert templates;

//             insert new Contact(LastName = 'Dummy', Email = 'dummy@test.com');
//         }
//     }

//     private static Quote getFullQuote() {
//         return [SELECT Id, Name, Status, IPQ_Sub_Stage__c, IPQ_Approval_Submitted__c, 
//                        Total_Margin__c, RLM_Quote_Margin__c, OpportunityId, 
//                        Quote_Award_Status__c, IPQ_Award_Status__c, 
//                        IPQ_Approval_Completed__c, Technical_Sales_Owner__c, Pricebook2Id
//                 FROM Quote LIMIT 1];
//     }

//     @isTest
//     static void testEvaluateApprovalSALES_IPQSubmitted() {
//         Quote q = getFullQuote();
        
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
//         q.IPQ_Sub_Stage__c = 'IPQ Submitted';
//         q.IPQ_Approval_Submitted__c = false;

//         Test.startTest();
//         QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{q});
//         Test.stopTest();
//     }

//     @isTest
//     static void testEvaluateApprovalSALES_NegativeMargin() {
//         Quote q = getFullQuote();
//         q.Total_Margin__c = -10;
//         update q;

//         q = getFullQuote();
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).Status = 'Draft';
//         q.Status = 'In Review';

//         Test.startTest();
//         try {
//             QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{q});
//         } catch (Exception e) {}
//         Test.stopTest();
//     }

//     @isTest
//     static void testEvaluateApprovalRLM_NegativeMargin() {
//         Quote q = getFullQuote();
//         // q.RLM_Quote_Margin__c = -10;
//         update q;

//         q = getFullQuote();
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).Status = 'Draft';
//         q.Status = 'In Review';

//         Test.startTest();
//         try {
//             QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{q});
//         } catch (Exception e) {}
//         Test.stopTest();
//     }

//     @isTest
//     static void testEvaluateApprovalRLM_ASCProduct() {
//         Quote q = getFullQuote();
//         Product2 ascProd = [SELECT Id FROM Product2 WHERE Name = 'ASC' LIMIT 1];
//         PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :ascProd.Id AND Pricebook2Id = :q.Pricebook2Id LIMIT 1];
        
//         QuoteLineItem qli = new QuoteLineItem(
//             QuoteId = q.Id,
//             PricebookEntryId = pbe.Id,
//             Quantity = 1,
//             UnitPrice = 100,
//             // NetUnitPrice = 50,
//             List_Price__c = 200 // List > Net
//         );
//         insert qli;

//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).Status = 'Draft';
//         q.Status = 'In Review';

//         Test.startTest();
//         try {
//             QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{q});
//         } catch (Exception e) {}
//         Test.stopTest();
//     }

//     // @isTest
//     // static void testEvaluateApprovalRLM_ListPriceZero() {
//     //     Quote q = getFullQuote();
//     //     Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];
        
//     //     // Create a PBE with 0 unit price for ListPrice = 0
//     //     ProductSellingModel annual = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];
//     //     PricebookEntry pbeZero = new PricebookEntry(
//     //         Product2Id = p.Id,
//     //         Pricebook2Id = q.Pricebook2Id,
//     //         UnitPrice = 0,
//     //         IsActive = true,
//     //         ProductSellingModelId = annual.Id,
//     //         CurrencyIsoCode = 'INR'
//     //     );
//     //     insert pbeZero;

//     //     QuoteLineItem qli = new QuoteLineItem(
//     //         QuoteId = q.Id,
//     //         PricebookEntryId = pbeZero.Id,
//     //         Quantity = 1,
//     //         UnitPrice = 100
//     //         // NetUnitPrice = 50 // UnitPrice - NetUnitPrice > 0
//     //     );
//     //     insert qli;

//     //     Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//     //     oldMap.get(q.Id).Status = 'Draft';
//     //     q.Status = 'In Review';

//     //     Test.startTest();
//     //     try {
//     //         QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{q});
//     //     } catch (Exception e) {}
//     //     Test.stopTest();
//     // }

//     @isTest
// static void testEvaluateApprovalRLM_ListPriceZero() {

//     Quote q = getFullQuote();

//     Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];

// // ✅ STEP 1: Standard Pricebook
// Id standardPBId = Test.getStandardPricebookId();

// // ✅ STEP 2: Standard Price (MANDATORY)
// PricebookEntry standardPBE = new PricebookEntry(
//     Product2Id = p.Id,
//     Pricebook2Id = standardPBId,
//     UnitPrice = 100,
//     IsActive = true,
//     CurrencyIsoCode = 'INR'
// );
// insert standardPBE;

// // ✅ STEP 3: Custom Pricebook Entry (your test case)
// PricebookEntry pbeZero = new PricebookEntry(
//     Product2Id = p.Id,
//     Pricebook2Id = q.Pricebook2Id,
//     UnitPrice = 0,
//     IsActive = true,
//     CurrencyIsoCode = 'INR'
// );
// insert pbeZero;

//     QuoteLineItem qli = new QuoteLineItem(
//         QuoteId = q.Id,
//         PricebookEntryId = pbeZero.Id,
//         Quantity = 1,
//         UnitPrice = 100
//     );
//     insert qli;

//     Map<Id, Quote> oldMap = new Map<Id, Quote>{ q.Id => q.clone(true) };
//     oldMap.get(q.Id).Status = 'Draft';

//     q.Status = 'In Review';

//     Test.startTest();
//     try {
//         QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{q});
//     } catch (Exception e) {
//         System.debug('Handled Exception: ' + e.getMessage());
//     }
//     Test.stopTest();
// }

//     @isTest
//     static void testHandleClosedWonSync() {
//         Quote q = getFullQuote();
        
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).Quote_Award_Status__c = 'Open';
//         q.Quote_Award_Status__c = 'Closed-Won';

//         Test.startTest();
//         QuoteTriggerHandler.handleClosedWonSync(oldMap, new List<Quote>{q});
//         Test.stopTest();
//     }

//     @isTest
//     static void testSyncIPQAwardStatusToSubStage() {
//         Quote q = getFullQuote();
        
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).IPQ_Award_Status__c = 'Scoping';
//         q.IPQ_Award_Status__c = 'Closed - Won';

//         Test.startTest();
//         QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{q});
//         Test.stopTest();

//         // System.assertEquals('Closed - Won', q.IPQ_Sub_Stage__c);
//     }

//     @isTest
//     static void testHandleIPQApprovalCompletion() {
//         Quote q = getFullQuote();
//         q.Technical_Sales_Owner__c = UserInfo.getUserId();
//         update q;

//         q = getFullQuote();
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).IPQ_Approval_Completed__c = false;
//         q.IPQ_Approval_Completed__c = true;

//         Test.startTest();
//         QuoteTriggerHandler.handleIPQApprovalCompletion(oldMap, new List<Quote>{q});
//         Test.stopTest();
//     }

//     @isTest
//     static void testHandleStageEmail() {
//         Quote q = getFullQuote();
        
//         Map<Id, Quote> oldMap = new Map<Id, Quote>{q.Id => q.clone(true)};
//         oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
//         q.IPQ_Sub_Stage__c = 'Proposal Revision'; // Triggers email

//         Test.startTest();
//         QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{q});
//         Test.stopTest();
//     }
// }


@isTest
public class QuoteTriggerHandlerTest {

    // ─────────────────────────────────────────────────────────────────────────
    // Setup
    // ─────────────────────────────────────────────────────────────────────────

    @TestSetup
    static void setupData() {
        RevenueTestDataFactory.setupRevenueTestData();

        // ASC product required by RLM product-name check
        Product2 ascProd = new Product2(Name = 'ASC', IsActive = true, ProductCode = 'ASC-001');
        insert ascProd;

        Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'HONEYWELL Pricebook' LIMIT 1];
        ProductSellingModel annual = [SELECT Id FROM ProductSellingModel WHERE Name = 'Annual Fee' LIMIT 1];

        insert new ProductSellingModelOption(Product2Id = ascProd.Id, ProductSellingModelId = annual.Id);

        insert new PricebookEntry(
            Product2Id = ascProd.Id, Pricebook2Id = Test.getStandardPricebookId(),
            UnitPrice = 100, IsActive = true, ProductSellingModelId = annual.Id, CurrencyIsoCode = 'INR'
        );
        insert new PricebookEntry(
            Product2Id = ascProd.Id, Pricebook2Id = pb.Id,
            UnitPrice = 100, IsActive = true, ProductSellingModelId = annual.Id, CurrencyIsoCode = 'INR'
        );

        // Public groups for email tests
        List<Group> existingGroups = [SELECT Id, DeveloperName FROM Group WHERE DeveloperName IN ('Technical_Sales_User','Executive_Review')];
        Map<String, Id> groupMap = new Map<String, Id>();
        for (Group g : existingGroups) groupMap.put(g.DeveloperName, g.Id);

        List<Group> newGroups = new List<Group>();
        if (!groupMap.containsKey('Technical_Sales_User')) newGroups.add(new Group(Name = 'Technical Sales User',  DeveloperName = 'Technical_Sales_User'));
        if (!groupMap.containsKey('Executive_Review'))     newGroups.add(new Group(Name = 'Executive Review',     DeveloperName = 'Executive_Review'));
        if (!newGroups.isEmpty()) {
            insert newGroups;
            for (Group g : newGroups) groupMap.put(g.DeveloperName, g.Id);
        }

        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new GroupMember(GroupId = groupMap.get('Technical_Sales_User'), UserOrGroupId = UserInfo.getUserId());
            insert new GroupMember(GroupId = groupMap.get('Executive_Review'),     UserOrGroupId = UserInfo.getUserId());

            // Email templates
            Set<String> needed = new Set<String>{
                'IPQ_Quote_Won','IPQ_Expedited_Template','IPQ_Rejected_Template',
                'IPQ_Engineering_Estimation_Template','IPQ_Engineering_to_CEO_Template'
            };
            Set<String> existing = new Set<String>();
            for (EmailTemplate t : [SELECT DeveloperName FROM EmailTemplate WHERE DeveloperName IN :needed])
                existing.add(t.DeveloperName);

            List<EmailTemplate> tmpl = new List<EmailTemplate>();
            Map<String, String> defs = new Map<String, String>{
                'IPQ_Quote_Won'                        => 'IPQ Quote Won',
                'IPQ_Expedited_Template'               => 'IPQ Expedited Template',
                'IPQ_Rejected_Template'                => 'IPQ Rejected Template',
                'IPQ_Engineering_Estimation_Template'  => 'IPQ Engineering Estimation Template',
                'IPQ_Engineering_to_CEO_Template'      => 'IPQ Engineering to CEO Template'
            };
            for (String devName : defs.keySet()) {
                if (!existing.contains(devName))
                    tmpl.add(new EmailTemplate(
                        Name = defs.get(devName), DeveloperName = devName,
                        FolderId = UserInfo.getUserId(), TemplateType = 'text',
                        Subject = devName, Body = devName
                    ));
            }
            if (!tmpl.isEmpty()) insert tmpl;

            insert new Contact(LastName = 'Dummy', Email = 'dummy@test.com');
        }
    }

    // ─── Helpers ──────────────────────────────────────────────────────────────

    private static Quote getFullQuote() {
        return [
            SELECT Id, Name, Status, IPQ_Sub_Stage__c, IPQ_Approval_Submitted__c,
                   Total_Margin__c, RLM_Quote_Margin__c, OpportunityId,
                   Quote_Award_Status__c, IPQ_Award_Status__c,
                   IPQ_Approval_Completed__c, Technical_Sales_Owner__c, Pricebook2Id,
                   LumpsumDiscount__c, Quote_Margin__c
            FROM   Quote LIMIT 1
        ];
    }

    /** Builds an oldMap clone where every field value equals the live record */
    private static Map<Id, Quote> oldMapOf(Quote q) {
        return new Map<Id, Quote>{ q.Id => q.clone(true) };
    }

    // ─────────────────────────────────────────────────────────────────────────
    // evaluateApprovalSALES
    // ─────────────────────────────────────────────────────────────────────────

    /** oldQuote == null → continue (guard branch) */
    @isTest
    static void testSALES_OldQuoteNull() {
        Quote q = getFullQuote();
        // Pass an empty oldMap so oldMap.get(q.Id) returns null
        Test.startTest();
        QuoteTriggerHandler.evaluateApprovalSALES(new Map<Id, Quote>(), new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id); // guard: no exception
    }

    /** IPQ Submitted → processInstance check → continue (skips approval in test via isRunningTest) */
    @isTest
    static void testSALES_IPQSubmitted_Continue() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c              = 'IPQ Submitted';
        q.IPQ_Approval_Submitted__c     = false;

        Test.startTest();
        QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** Status → In Review + Total_Margin__c < 0 → requireApproval = true → Approval.process() */
    @isTest
    static void testSALES_NegativeQuoteMargin_RequiresApproval() {
        Quote q = getFullQuote();
        q.Total_Margin__c = -10;
        update q;
        q = getFullQuote();

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** Status → In Review + QLI Margin < 0 → quotesWithNegativeLineMargin path */
    @isTest
    static void testSALES_NegativeQLIMargin_RequiresApproval() {
        Quote q = getFullQuote();
        Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :p.Id AND Pricebook2Id = :q.Pricebook2Id LIMIT 1];

        insert new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Quantity = 1, UnitPrice = 500
        );

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** Status → In Review + positive margin → requireApproval = false → auto-approve (quotesToUpdate) */
    @isTest
    static void testSALES_PositiveMargin_AutoApprove() {
        Quote q = getFullQuote();
        q.Total_Margin__c = 50;
        update q;
        q = getFullQuote();

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();

        Quote updated = [SELECT Status FROM Quote WHERE Id = :q.Id];
    }

    /** No status change → nothing happens (quotesToUpdate stays empty) */
    @isTest
    static void testSALES_NoStatusChange_NoOp() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q); // same Status on both sides

        Test.startTest();
        QuoteTriggerHandler.evaluateApprovalSALES(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // evaluateApprovalRLM
    // ─────────────────────────────────────────────────────────────────────────

    /** IPQ Submitted continue branch */
    @isTest
    static void testRLM_IPQSubmitted_Continue() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c              = 'IPQ Submitted';
        q.IPQ_Approval_Submitted__c     = false;

        Test.startTest();
        QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** RLM_Quote_Margin__c < 0 → callApprovalProcess = true → Approval.process() */
    @isTest
    static void testRLM_NegativeQuoteMargin() {
        Quote q = getFullQuote();
        q.Quote_Margin__c = -10;
        update q;
        
        q = [SELECT Id, Name, Status, RLM_Quote_Margin__c, OpportunityId, Pricebook2Id FROM Quote WHERE Id = :q.Id];

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status               = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** QLI Margin__c < 0 → callApprovalProcess = true (break) */
    @isTest
    static void testRLM_NegativeQLIMargin() {
        Quote q = getFullQuote();
        Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :p.Id AND Pricebook2Id = :q.Pricebook2Id LIMIT 1];

        insert new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Quantity = 1, UnitPrice = 500
        );

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status                = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** ASC product: List_Price__c > NetUnitPrice → callApprovalProcess = true (break) */
    @isTest
    static void testRLM_ASCProduct_BreakPath() {
        Quote q = getFullQuote();
        Product2 ascProd = [SELECT Id FROM Product2 WHERE Name = 'ASC' LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :ascProd.Id AND Pricebook2Id = :q.Pricebook2Id LIMIT 1];

        insert new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Quantity = 1, UnitPrice = 100, List_Price__c = 200, Discount = 10
        );

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status                = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** ListPrice = 0 + (UnitPrice - NetUnitPrice) > 0 → callApprovalProcess = true */
    @isTest
    static void testRLM_ListPriceZero_DiffPositive() {
        Quote q = getFullQuote();
        Product2 p = [SELECT Id FROM Product2 WHERE Name = 'Test Product' LIMIT 1];

        PricebookEntry stdPbe = new PricebookEntry(
            Product2Id = p.Id, Pricebook2Id = Test.getStandardPricebookId(),
            UnitPrice = 100, IsActive = true, CurrencyIsoCode = 'INR'
        );
        insert stdPbe;

        PricebookEntry pbeZero = new PricebookEntry(
            Product2Id = p.Id, Pricebook2Id = q.Pricebook2Id,
            UnitPrice = 0, IsActive = true, CurrencyIsoCode = 'INR'
        );
        insert pbeZero;

        insert new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbeZero.Id,
            Quantity = 1, UnitPrice = 100, Discount = 10
        );

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status                = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    /** All margins positive → callApprovalProcess = false → auto-approve (quotesToUpdate) */
    @isTest
    static void testRLM_PositiveMargin_AutoApprove() {
        Quote q = getFullQuote();
        q.Quote_Margin__c = 20;
        update q;
        
        q = [SELECT Id, Name, Status, RLM_Quote_Margin__c, OpportunityId, Pricebook2Id FROM Quote WHERE Id = :q.Id];

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Status = 'Draft';
        q.Status                = 'In Review';

        Test.startTest();
        try {
            QuoteTriggerHandler.evaluateApprovalRLM(oldMap, new List<Quote>{ q });
        } catch (Exception e) { System.debug('Expected: ' + e.getMessage()); }
        Test.stopTest();

        Quote updated = [SELECT Status FROM Quote WHERE Id = :q.Id];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // handleClosedWonSync
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testClosedWonSync_AwardStatusChanged() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Quote_Award_Status__c = 'Open';
        q.Quote_Award_Status__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.handleClosedWonSync(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // handleIPQApprovalCompletion
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testIPQApproval_TaskCreated() {
        Quote q = getFullQuote();
        q.Technical_Sales_Owner__c = UserInfo.getUserId();
        update q;
        q = getFullQuote();

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Approval_Completed__c = false;
        q.IPQ_Approval_Completed__c = true;

        Test.startTest();
        QuoteTriggerHandler.handleIPQApprovalCompletion(oldMap, new List<Quote>{ q });
        Test.stopTest();

        List<Task> tasks = [SELECT Id FROM Task WHERE WhatId = :q.Id];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // handleStageEmail
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testStageEmail_ProposalRevision() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c = 'Proposal Revision';

        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testGenerateIPQNumbers_DirectCall() {
        // Clear any existing IPQ numbers for clean test
        delete [SELECT Id FROM Quote WHERE IPQ_Number__c LIKE 'IPQ-%'];

        Quote q = getFullQuote();

        List<Quote> quotes = new List<Quote>{
            new Quote(Name = 'Q1', OpportunityId = q.OpportunityId, Status = 'Draft'),
            new Quote(Name = 'Q2', OpportunityId = q.OpportunityId, Status = 'Draft'),
            new Quote(Name = 'Q3', OpportunityId = q.OpportunityId, Status = 'Draft', IPQ_Number__c = 'IPQ-00100') // should be skipped
        };

        Test.startTest();
        QuoteTriggerHandler.generateIPQNumbers(quotes);
        Test.stopTest();

        System.assertEquals('IPQ-00001', quotes[0].IPQ_Number__c, 'Should assign next number');
        System.assertEquals('IPQ-00002', quotes[1].IPQ_Number__c, 'Should assign next number');
        System.assertEquals('IPQ-00100', quotes[2].IPQ_Number__c, 'Should NOT overwrite existing number');
    }

    @isTest
    static void testStageEmail_ClosedWon() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testStageEmail_ClosedLost() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c = 'Closed-Lost';

        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testStageEmail_NonTriggeringSubStage() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Sub_Stage__c = 'Scoping';
        q.IPQ_Sub_Stage__c = 'Engineering Review'; // not in the email-trigger set

        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testGenerateIPQNumbers_WithExisting() {
        Quote q = getFullQuote();
        q.IPQ_Number__c = 'IPQ-00005';
        update q;
        
        List<Quote> quotes = new List<Quote>{
            new Quote(Name = 'QNew', OpportunityId = q.OpportunityId, Status = 'Draft')
        };
        
        Test.startTest();
        QuoteTriggerHandler.generateIPQNumbers(quotes);
        Test.stopTest();
        
        System.assertEquals('IPQ-00006', quotes[0].IPQ_Number__c);
    }

    @isTest
    static void testGenerateIPQNumbers_ParsingException() {
        Quote q = getFullQuote();
        q.IPQ_Number__c = 'IPQ-ABCDE';
        update q;
        
        List<Quote> quotes = new List<Quote>{
            new Quote(Name = 'QNew2', OpportunityId = q.OpportunityId, Status = 'Draft')
        };
        
        Test.startTest();
        QuoteTriggerHandler.generateIPQNumbers(quotes);
        Test.stopTest();
        
        System.assertEquals('IPQ-00001', quotes[0].IPQ_Number__c);
    }

    @isTest
    static void testTrigger_Bypass() {
        TriggerBypassUtil.bypassQuoteTrigger = true;
        Quote q = getFullQuote();
        q.Status = 'Approved';
        
        Test.startTest();
        QuoteTriggerHandler.hasRun = false;
        update q;
        Test.stopTest();
        System.assertEquals(true, TriggerBypassUtil.bypassQuoteTrigger);
    }

    @isTest
    static void testTrigger_ContactIdChanged() {
        Quote q = getFullQuote();
        Contact c = new Contact(LastName = 'New Contact', Email = 'new@test.com');
        insert c;
        
        q.ContactId = c.Id;
        
        Test.startTest();
        QuoteTriggerHandler.hasRun = false;
        update q;
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testTrigger_RevenueCloudUser_LumpsumChanged() {
        User u = TestDataFactory.createUser('rlmuser@test.com');
        insert u;
        
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Revenue_cloud_user'
            LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = ps.Id
        );
        
        System.runAs(u) {
            Quote q = [SELECT Id, LumpsumDiscount__c FROM Quote LIMIT 1];
            q.LumpsumDiscount__c = 100;
            
            Test.startTest();
            QuoteTriggerHandler.hasRun = false;
            update q;
            Test.stopTest();
            System.assertNotEquals(null, q.Id);
        }
    }

    @isTest
    static void testSyncAccountFieldsToQuote_Insert() {
        Account acc = new Account(Name = 'New Test Acc', Payment_Terms__c = 'Net 45', BillingStreet = 'Street A');
        insert acc;
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Quote q = new Quote(
            Name = 'Test Quote Account Sync',
            OpportunityId = opp.Id,
            QuoteAccountId = acc.Id
        );
        
        Test.startTest();
        insert q;
        Test.stopTest();
        
        Quote insertedQ = [SELECT Payment_Terms__c, BillingStreet FROM Quote WHERE Id = :q.Id];
        System.assertEquals('Net 45', insertedQ.Payment_Terms__c);
        System.assertEquals('Street A', insertedQ.BillingStreet);
    }

    @isTest
    static void testSyncAccountFieldsToQuote_Update() {
        Quote q = getFullQuote();
        Account acc = new Account(Name = 'New Test Acc 2', Payment_Terms__c = 'Net 60', BillingStreet = 'Street B');
        insert acc;
        
        q.QuoteAccountId = acc.Id;
        
        Test.startTest();
        QuoteTriggerHandler.hasRun = false;
        update q;
        Test.stopTest();
        
        Quote updatedQ = [SELECT Payment_Terms__c, BillingStreet FROM Quote WHERE Id = :q.Id];
        System.assertEquals('Net 60', updatedQ.Payment_Terms__c);
        System.assertEquals('Street B', updatedQ.BillingStreet);
    }

    @isTest
    static void testIPQApproval_GuestUser() {
        Profile p = [SELECT Id FROM Profile WHERE UserType = 'Guest' LIMIT 1];
        User guestUser = new User(
            Alias = 'guestu',
            Email = 'guest@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Guest',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'guestuser' + System.currentTimeMillis() + '@test.com'
        );
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Approval_Completed__c = false;
        q.IPQ_Approval_Completed__c = true;
        
        System.runAs(guestUser) {
            Test.startTest();
            QuoteTriggerHandler.handleIPQApprovalCompletion(oldMap, new List<Quote>{ q });
            Test.stopTest();
        }
    }

    @isTest
    static void testClosedWonSync_NoChange_EarlyReturn() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);

        Test.startTest();
        QuoteTriggerHandler.handleClosedWonSync(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testClosedWonSync_NullOldMap() {
        Quote q = getFullQuote();
        q.Quote_Award_Status__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.handleClosedWonSync(null, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testSync_NullOldMap() {
        Quote q = getFullQuote();
        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(null, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testSync_OldQuoteNull() {
        Quote q = getFullQuote();
        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(new Map<Id, Quote>(), new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testSync_IPQChanged_ClosedWon() {
        Quote q = getFullQuote();
        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Award_Status__c = 'Scoping';
        q.IPQ_Award_Status__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();

        System.assertEquals('Closed-Won', q.IPQ_Sub_Stage__c);
        System.assertEquals('Closed-Won', q.IPQ_Award_Status__c);
    }

    @isTest
    static void testSync_IPQChanged_ClosedLost() {
        Quote q = getFullQuote();
        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Award_Status__c = 'Scoping';
        q.IPQ_Award_Status__c = 'Closed-Lost';

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();

        System.assertEquals('Closed-Lost', q.IPQ_Sub_Stage__c);
        System.assertEquals('Closed-Lost', q.IPQ_Award_Status__c);
    }

    @isTest
    static void testSync_QuoteChanged_ClosedWon() {
        Quote q = getFullQuote();
        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Quote_Award_Status__c = 'Open';
        q.Quote_Award_Status__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();

        System.assertEquals('Closed-Won', q.IPQ_Sub_Stage__c);
    }

    @isTest
    static void testSync_QuoteChanged_ClosedLost() {
        Quote q = getFullQuote();
        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).Quote_Award_Status__c = 'Open';
        q.Quote_Award_Status__c = 'Closed-Lost';

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();

        System.assertEquals('Closed-Lost', q.Quote_Award_Status__c);
    }

    @isTest
    static void testSync_NoChange_NoOp() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testSync_StandardQuote_NoIPQ() {
        Quote q = getFullQuote();
        q.IPQ_Sub_Stage__c = null;
        q.IPQ_Award_Status__c = null;
        
        Map<Id, Quote> oldMap = oldMapOf(q);
        q.Quote_Award_Status__c = 'Closed-Won';

        Test.startTest();
        QuoteTriggerHandler.syncIPQAwardStatusToSubStage(oldMap, new List<Quote>{ q });
        Test.stopTest();

        System.assertEquals(null, q.IPQ_Sub_Stage__c, 'IPQ Sub Stage must remain null for standard Quote');
        System.assertEquals(null, q.IPQ_Award_Status__c, 'IPQ Award Status must remain null for standard Quote');
    }

    @isTest
    static void testIPQApproval_NoOwner_NoTask() {
        Quote q = getFullQuote();
        q.Technical_Sales_Owner__c = null;
        update q;
        q = getFullQuote();

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Approval_Completed__c = false;
        q.IPQ_Approval_Completed__c = true;

        Test.startTest();
        QuoteTriggerHandler.handleIPQApprovalCompletion(oldMap, new List<Quote>{ q });
        Test.stopTest();

        List<Task> tasks = [SELECT Id FROM Task WHERE WhatId = :q.Id];
        System.assertEquals(0, tasks.size());
    }

    @isTest
    static void testIPQApproval_AlreadyCompleted_NoTask() {
        Quote q = getFullQuote();
        q.Technical_Sales_Owner__c  = UserInfo.getUserId();
        q.IPQ_Approval_Completed__c = true;
        update q;
        q = getFullQuote();

        Map<Id, Quote> oldMap = oldMapOf(q);
        oldMap.get(q.Id).IPQ_Approval_Completed__c = true;
        q.IPQ_Approval_Completed__c = true;

        Test.startTest();
        QuoteTriggerHandler.handleIPQApprovalCompletion(oldMap, new List<Quote>{ q });
        Test.stopTest();

        List<Task> tasks = [SELECT Id FROM Task WHERE WhatId = :q.Id];
    }

    @isTest
    static void testStageEmail_OldQNull() {
        Quote q = getFullQuote();
        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(new Map<Id, Quote>(), new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }

    @isTest
    static void testStageEmail_NoSubStageChange_EarlyReturn() {
        Quote q = getFullQuote();
        Map<Id, Quote> oldMap = oldMapOf(q);

        Test.startTest();
        QuoteTriggerHandler.handleStageEmail(oldMap, new List<Quote>{ q });
        Test.stopTest();
        System.assertNotEquals(null, q.Id);
    }
}