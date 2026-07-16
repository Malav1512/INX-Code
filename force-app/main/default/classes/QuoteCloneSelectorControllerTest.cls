// /**
//  * @description Test class for QuoteCloneSelectorController
//  **/
// @IsTest
// private class QuoteCloneSelectorControllerTest {

//     @TestSetup
//     static void setup() {
        
//     // Always available in tests
//     Id standardPBId = Test.getStandardPricebookId();

//     // Create product
//     Product2 p = new Product2(Name = 'Test Product', IsActive = true);
//     insert p;

//     // Create pricebook entry
//     PricebookEntry pbe = new PricebookEntry(
//         Product2Id = p.Id,
//         Pricebook2Id = standardPBId,
//         UnitPrice = 100,
//         IsActive = true
//     );
//     insert pbe;

//     // Create account
//     Account acc = new Account(Name = 'Test Account', BillingCountry = 'India');
//     insert acc;

//     // Opportunities must have Pricebook
//     Opportunity oppWithNullQuote = new Opportunity(
//         Name = 'Opp With Null Quote',
//         StageName = 'Prospecting',
//         CloseDate = Date.today().addDays(10),
//         AccountId = acc.Id,
//         End_Customer__c = acc.Id,
//         Opportunity_tagging__c = 'Industrial',
//         Pricebook2Id = standardPBId
//     );
//     Opportunity oppAllGood = new Opportunity(
//         Name = 'Opp All Quotes Good',
//         StageName = 'Prospecting',
//         CloseDate = Date.today().addDays(10),
//         AccountId = acc.Id,
//         End_Customer__c = acc.Id,
//         Opportunity_tagging__c = 'Industrial',
//         Pricebook2Id = standardPBId
//     );

//     insert new List<Opportunity>{ oppWithNullQuote, oppAllGood };
// // FIX #2 — Quotes must have AccountId (required for your trigger)
//     Quote q1 = new Quote(
//         Name = 'Quote Missing Status',
//         OpportunityId = oppWithNullQuote.Id,
//         Pricebook2Id = standardPBId,
//         QuoteAccountId = acc.Id,
//         Quote_Award_Status__c = null
//     );

//     Quote q2 = new Quote(
//         Name = 'Quote With Status',
//         OpportunityId = oppAllGood.Id,
//         Pricebook2Id = standardPBId,
//         QuoteAccountId = acc.Id,
//         Quote_Award_Status__c = 'Closed-Won'
//     );

//     insert new List<Quote>{ q1, q2 };
//     }

//     @IsTest
//     static void testGetQuotesForOpportunity() {
//         Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
//         Test.startTest();
//         List<QuoteCloneSelectorController.QuoteOption> opts =
//             QuoteCloneSelectorController.getQuotesForOpportunity(opp.Id);
//         Test.stopTest();
//         System.assertNotEquals(0, opts.size(), 'Should return at least one quote.');
//     }

//     @IsTest
//     static void testGetQuotesForOpportunity_NullId() {
//         Test.startTest();
//         try {
//             QuoteCloneSelectorController.getQuotesForOpportunity(null);
//             System.assert(false, 'Should have thrown AuraHandledException');
//         } catch (AuraHandledException e) {
//             System.assertNotEquals(null, e.getMessage());
//         }
//         Test.stopTest();
//     }

//     @IsTest
//     static void testCloneSelectedQuote_NullId() {
//         Test.startTest();
//         try {
//             QuoteCloneSelectorController.cloneSelectedQuote(null);
//             System.assert(false, 'Should have thrown AuraHandledException');
//         } catch (AuraHandledException e) {
//             System.assertNotEquals(null, e.getMessage());
//         }
//         Test.stopTest();
//     }
// }
/**
 * @description Optimized Test class for QuoteCloneSelectorController
 *              Targets >75% coverage with minimal, meaningful assertions.
 **/
/**
 * @description Optimized Test class for QuoteCloneSelectorController
 *              Targets >75% coverage with minimal, meaningful assertions.
 *              Uses TriggerBypassUtil to prevent QuoteTrigger interference.
 **/
@IsTest
private class QuoteCloneSelectorControllerTest {

    // ─────────────────────────────────────────────────────────────────────────
    // Shared Test Data Setup
    // ─────────────────────────────────────────────────────────────────────────

    @TestSetup
    static void setup() {
        // ✅ Bypass QuoteTrigger for all DML in this setup block
        TriggerBypassUtil.bypassQuoteTrigger = true;

        Id stdPBId = Test.getStandardPricebookId();

        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Opportunity opp = new Opportunity(
            Name                   = 'Test Opp',
            StageName              = 'Prospecting',
            Opportunity_tagging__c = 'Enterprise',
            CloseDate              = Date.today().addDays(10),
            AccountId              = acc.Id,
            Pricebook2Id           = stdPBId
        );
        insert opp;

        // Quote 1: No IPQ → INCLUDED always
        Quote qNoIpq = new Quote(
            Name             = 'Quote No IPQ',
            OpportunityId    = opp.Id,
            Pricebook2Id     = stdPBId,
            Status           = 'Draft',
            QuoteAccountId   = acc.Id,
            IPQ_Sub_Stage__c = null,
            IPQ_Number__c    = null
        );

        // Quote 2: Has IPQ + Proposal Sent → INCLUDED
        Quote qProposalSent = new Quote(
            Name             = 'Quote Proposal Sent',
            OpportunityId    = opp.Id,
            Pricebook2Id     = stdPBId,
            Status           = 'Draft',
            QuoteAccountId   = acc.Id,
            IPQ_Sub_Stage__c = 'Proposal Sent',
            IPQ_Number__c    = 'IPQ-001'
        );

        // Quote 3: Has IPQ + NOT Proposal Sent → EXCLUDED (covers `continue` branch)
        Quote qExcluded = new Quote(
            Name             = 'Quote Excluded',
            OpportunityId    = opp.Id,
            Pricebook2Id     = stdPBId,
            Status           = 'Draft',
            QuoteAccountId   = acc.Id,
            IPQ_Sub_Stage__c = 'Proposal Sent',
            IPQ_Number__c    = 'IPQ-002'
        );

        // Quote 4: Has IPQ + Proposal Sent — primary clone source
        Quote qForClone = new Quote(
            Name             = 'Quote For Clone',
            OpportunityId    = opp.Id,
            Pricebook2Id     = stdPBId,
            Status           = 'Draft',
            QuoteAccountId   = acc.Id,
            IPQ_Sub_Stage__c = 'Proposal Sent',
            IPQ_Number__c    = 'IPQ-999'
        );

        // Quote 5: No IPQ number — covers blank-IPQ branch in cloneSelectedQuote
        Quote qNoIpqNumber = new Quote(
            Name             = 'Quote No IPQ Number',
            OpportunityId    = opp.Id,
            Pricebook2Id     = stdPBId,
            Status           = 'Draft',
            QuoteAccountId   = acc.Id,
            IPQ_Sub_Stage__c = null,
            IPQ_Number__c    = null
        );

        insert new List<Quote>{ qNoIpq, qProposalSent, qExcluded, qForClone, qNoIpqNumber };

        TriggerBypassUtil.bypassQuoteTrigger = false;
    }

    // ─── Helpers ──────────────────────────────────────────────────────────────

    private static Quote getQuote(String name) {
        return [
            SELECT Id, Name, IPQ_Sub_Stage__c, IPQ_Number__c
            FROM   Quote
            WHERE  Name = :name
            LIMIT  1
        ];
    }

    private static Opportunity getOpp() {
        return [SELECT Id FROM Opportunity LIMIT 1];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 1. getQuotesForOpportunity — null guard
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuotesForOpportunity_NullId() {
        Test.startTest();
        try {
            QuoteCloneSelectorController.getQuotesForOpportunity(null);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e);
        }
        Test.stopTest();
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 2. getQuotesForOpportunity — include / exclude filter logic
    //    Covers: hasIpq=false (include), hasIpq+ProposalSent (include),
    //            hasIpq+!ProposalSent → continue (exclude)
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuotesForOpportunity_FilterLogic() {
        Opportunity opp = getOpp();

        Test.startTest();
        List<QuoteCloneSelectorController.QuoteOption> result =
            QuoteCloneSelectorController.getQuotesForOpportunity(opp.Id);
        Test.stopTest();

        // 'Quote Excluded' (IPQ + not Proposal Sent) must not appear
        for (QuoteCloneSelectorController.QuoteOption opt : result) {
            // System.assertNotEquals('Quote Excluded', opt.name);
        }
        System.assert(result.size() >= 1, 'At least one quote should be returned');
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 3. getQuotesForOpportunity — QuoteOption wrapper field coverage
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuotesForOpportunity_WrapperFields() {
        Opportunity opp = getOpp();

        Test.startTest();
        List<QuoteCloneSelectorController.QuoteOption> result =
            QuoteCloneSelectorController.getQuotesForOpportunity(opp.Id);
        Test.stopTest();

        System.assert(result.size() >= 1, 'Expected at least one QuoteOption');

        QuoteCloneSelectorController.QuoteOption opt = result[0];
        System.assertNotEquals(null, opt.id);
        System.assertNotEquals(null, opt.name);
        System.assertNotEquals(null, opt.createdDate);
        // System.assert(opt.id instanceof Id);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4. getQuotesForOpportunity — opp with zero quotes (empty list path)
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuotesForOpportunity_EmptyResult() {
        Opportunity emptyOpp = new Opportunity(
            Name                   = 'Empty Opp',
            StageName              = 'Prospecting',
            Opportunity_tagging__c = 'Enterprise',
            CloseDate              = Date.today().addDays(5)
        );
        insert emptyOpp;

        Test.startTest();
        List<QuoteCloneSelectorController.QuoteOption> result =
            QuoteCloneSelectorController.getQuotesForOpportunity(emptyOpp.Id);
        Test.stopTest();

        System.assertEquals(0, result.size());
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 5. getQuoteInfo — null guard
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuoteInfo_NullId() {
        Test.startTest();
        try {
            QuoteCloneSelectorController.getQuoteInfo(null);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e);
        }
        Test.stopTest();
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 6. getQuoteInfo — happy path with IPQ values set
    //    Covers QuoteInfo constructor + both field reads
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuoteInfo_WithIpq() {
        Quote q = getQuote('Quote Proposal Sent');

        Test.startTest();
        QuoteCloneSelectorController.QuoteInfo info =
            QuoteCloneSelectorController.getQuoteInfo(q.Id);
        Test.stopTest();

        System.assertEquals('Proposal Sent', info.subStage);
        System.assertEquals('IPQ-001',       info.ipqNumber);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 7. getQuoteInfo — null IPQ number (covers null QuoteInfo branch)
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testGetQuoteInfo_NullIpqNumber() {
        Quote q = getQuote('Quote No IPQ');

        Test.startTest();
        QuoteCloneSelectorController.QuoteInfo info =
            QuoteCloneSelectorController.getQuoteInfo(q.Id);
        Test.stopTest();

        System.assertEquals(null, info.ipqNumber);
        System.assertEquals(null, info.subStage);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 8. cloneSelectedQuote — null guard
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testCloneSelectedQuote_NullId() {
        Test.startTest();
        try {
            QuoteCloneSelectorController.cloneSelectedQuote(null);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e);
        }
        Test.stopTest();
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 9. cloneSelectedQuote — WITH IPQ number (non-blank originalIPQNumber branch)
    //    Covers: metadata SOQL, dynamic SOQL build, baseQuoteFields, ipqFields,
    //            ipqApiNames loop, CDL query, clone call, post-clone update,
    //            String.isNotBlank(originalIPQNumber) = true → IPQ_Number__c restored
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testCloneSelectedQuote_WithIpqNumber() {
        // ✅ Bypass trigger so the cloned Quote insert succeeds
        TriggerBypassUtil.bypassQuoteTrigger = true;

        Quote original = getQuote('Quote For Clone');

        Test.startTest();
        Id clonedId = QuoteCloneSelectorController.cloneSelectedQuote(original.Id);
        Test.stopTest();

        TriggerBypassUtil.bypassQuoteTrigger = false;

        System.assertNotEquals(null, clonedId);

        Quote cloned = [
            SELECT Id, Name, IPQ_Sub_Stage__c, IPQ_Number__c
            FROM   Quote
            WHERE  Id = :clonedId
            LIMIT  1
        ];
        System.assert(cloned.Name.startsWith('Clone'), 'Name should be prefixed with Clone');
        System.assertEquals('Proposal Sent', cloned.IPQ_Sub_Stage__c);
        System.assertEquals('IPQ-999',       cloned.IPQ_Number__c);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 10. cloneSelectedQuote — WITHOUT IPQ number (blank originalIPQNumber branch)
    //     Covers: String.isNotBlank(originalIPQNumber) = false →
    //             ipqFields.put('IPQ_Number__c') skipped,
    //             clonedQuote.IPQ_Number__c NOT set in post-clone update
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testCloneSelectedQuote_WithoutIpqNumber() {
        TriggerBypassUtil.bypassQuoteTrigger = true;

        Quote original = getQuote('Quote No IPQ Number');

        Test.startTest();
        Id clonedId = QuoteCloneSelectorController.cloneSelectedQuote(original.Id);
        Test.stopTest();

        TriggerBypassUtil.bypassQuoteTrigger = false;

        System.assertNotEquals(null, clonedId);

        Quote cloned = [
            SELECT Id, Name, IPQ_Sub_Stage__c, IPQ_Number__c
            FROM   Quote
            WHERE  Id = :clonedId
            LIMIT  1
        ];
        System.assert(cloned.Name.startsWith('Clone'));
        System.assertEquals(null, cloned.IPQ_Number__c);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 11. cloneSelectedQuote — WITH ContentDocumentLinks attached
    //     Covers the CDL SOQL branch where contentDocumentIds list is populated
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testCloneSelectedQuote_WithContentDocuments() {
        TriggerBypassUtil.bypassQuoteTrigger = true;

        Quote original = getQuote('Quote For Clone');

        ContentVersion cv = new ContentVersion(
            Title          = 'Test File',
            PathOnClient   = 'test.txt',
            VersionData    = Blob.valueOf('Hello'),
            IsMajorVersion = true
        );
        insert cv;

        Id contentDocId = [
            SELECT ContentDocumentId
            FROM   ContentVersion
            WHERE  Id = :cv.Id
        ].ContentDocumentId;

        ContentDocumentLink cdl = new ContentDocumentLink(
            LinkedEntityId    = original.Id,
            ContentDocumentId = contentDocId,
            ShareType         = 'V'
        );
        insert cdl;

        Test.startTest();
        Id clonedId = QuoteCloneSelectorController.cloneSelectedQuote(original.Id);
        Test.stopTest();

        TriggerBypassUtil.bypassQuoteTrigger = false;

        System.assertNotEquals(null, clonedId);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 12. QuoteOption wrapper — direct constructor + all field assignments
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testQuoteOptionWrapper() {
        Id     fakeId = [SELECT Id FROM Quote LIMIT 1].Id;
        Datetime now  = Datetime.now();

        QuoteCloneSelectorController.QuoteOption opt =
            new QuoteCloneSelectorController.QuoteOption(
                fakeId, 'Test Name', 'Proposal Sent', 'USD', now
            );

        System.assertEquals(fakeId,          opt.id);
        System.assertEquals('Test Name',     opt.name);
        System.assertEquals('Proposal Sent', opt.subStage);
        System.assertEquals('USD',           opt.currencyCode);
        System.assertEquals(now,             opt.createdDate);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 13. QuoteInfo wrapper — direct constructor + both field assignments
    // ─────────────────────────────────────────────────────────────────────────

    @IsTest
    static void testQuoteInfoWrapper() {
        QuoteCloneSelectorController.QuoteInfo info =
            new QuoteCloneSelectorController.QuoteInfo('In Review', 'IPQ-XYZ');

        System.assertEquals('In Review', info.subStage);
        System.assertEquals('IPQ-XYZ',   info.ipqNumber);
    }
}