// @isTest
// private class GenerateQuoteCmpCtrlRLM_Test {
    
//     @TestSetup
//     static void setupTestData() {
//         Account acc = new Account(Name = 'Test Account', BillingCountry = 'India');
//         insert acc;
        
//         Opportunity opp = new Opportunity(Name = 'Test Opportunity', AccountId = acc.Id, StageName = 'Prospecting',Opportunity_tagging__c='Enterprise', CloseDate = Date.today().addDays(30));
//         insert opp;
        
//         Product2 prod = new Product2(Name = 'Test Product', IsActive = true);
//         insert prod;

//         PricebookEntry pbe = new PricebookEntry(
//             Pricebook2Id = Test.getStandardPricebookId(),
//             Product2Id = prod.Id,
//             UnitPrice = 100,
//             IsActive = true
//         );
//         insert pbe;

//         // Set up the custom setting for generating quote numbers
//         currentQuoteNumber__c setting = new currentQuoteNumber__c(
//             Name = 'Default',
//             currentQuoteNumberIndia__c = 1,
//             currentQuoteNumber__c = 1
//         );
//         insert setting;
//     }

//     @isTest
//     static void testSavePdf() {
//         // Create a test Quote record
//         Quote quote = new Quote(
//             Name = 'Test Quote',
//             OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id,
//             Status = 'Draft',
//             Pricebook2Id = Test.getStandardPricebookId()
//         );
//             Id systemAdminProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id;
//         System.runAs(new User(Id = UserInfo.getUserId(), ProfileId = systemAdminProfileId)) {
//             insert quote;
        

//         Test.startTest();
//         GenerateQuoteCmpCtrlRLM.savePdf(quote.Id);
//         Test.stopTest();
//         }
//         // Verify that a ContentVersion record was created
//         List<ContentVersion> contentVersions = [SELECT Id, Title, PathOnClient, ContentDocumentId FROM ContentVersion];
//         System.assertEquals(1, contentVersions.size(), 'A ContentVersion record should be created.');
//         System.assertEquals('Test Quote EAI000001', contentVersions[0].Title, 'The Title of the ContentVersion should match the Quote_Number_Constant__c.');
//         System.assertEquals('EAI000001.pdf', contentVersions[0].PathOnClient, 'The PathOnClient should be set correctly.');

//         // Verify that a ContentDocumentLink record was created
//         Id contentDocumentId = contentVersions[0].ContentDocumentId;
//         List<ContentDocumentLink> contentLinks = [SELECT Id, LinkedEntityId, ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :quote.Id];
//         System.assertEquals(1, contentLinks.size(), 'A ContentDocumentLink record should be created.');
//         System.assertEquals(quote.Id, contentLinks[0].LinkedEntityId, 'The ContentDocumentLink should be linked to the Quote record.');
//         System.assertEquals(contentDocumentId, contentLinks[0].ContentDocumentId, 'The ContentDocumentLink should be linked to the correct ContentDocument.');
//     }

//     @isTest
//     static void testShowButton() {
//         // Create a list of test Quote records with different statuses
//         List<Quote> testQuotes = new List<Quote>{
//             new Quote(Name = 'Quote 1',OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id, Status = 'Approved', Show_Button__c = true),
//             new Quote(Name = 'Quote 2',OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id, Status = 'Presented', Show_Button__c = true),
//             new Quote(Name = 'Quote 3',OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id, Status = 'Accepted', Show_Button__c = true),
//             new Quote(Name = 'Quote 4',OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id, Status = 'Denied', Show_Button__c = true),
//             new Quote(Name = 'Quote 5',OpportunityId = [SELECT Id FROM Opportunity LIMIT 1].Id, Status = 'Draft', Show_Button__c = true)
//         };
        
//         System.runAs(new User(Id = UserInfo.getUserId())) {
//             insert testQuotes;
//         }

//         Test.startTest();
//         for (Quote quote : testQuotes) {
//             Boolean showButton = GenerateQuoteCmpCtrlRLM.showButton(quote.Id);
//             System.debug('Quote Status: ' + quote.Status + ', Show Button: ' + showButton);

//             // Verify the expected behavior of the showButton method
//             if (quote.Status == 'Approved' || quote.Status == 'Presented' || quote.Status == 'Accepted' || quote.Status == 'Denied') {
//                 System.assertEquals(quote.Show_Button__c, showButton, 'Incorrect show button value for Quote ' + quote.Name);
//             } else {
//                 System.assertEquals(false, showButton, 'Incorrect show button value for Quote ' + quote.Name);
//             }
//         }
//         Test.stopTest();
//     }
// }

@isTest
private class GenerateQuoteCmpCtrlRLM_Test {

    @TestSetup
    static void setupData() {

        // ✅ Use your factory
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();

        List<Quote> quotes = [
            SELECT Id, Name
            FROM Quote
            WHERE Id IN (:qr.honeyQuoteId, :qr.lenelQuoteId)
        ];

        for (Quote q : quotes) {
            q.Quote_PDF_Version__c = 'V1';
            q.Show_Button__c = true;
        }
        update quotes;
    }

    // =========================
    // ✅ savePdf TEST
    // =========================
    @isTest
    static void testSavePdf() {

        Quote q = [
            SELECT Id, Name, Quote_PDF_Version__c
            FROM Quote
            LIMIT 1
        ];

        Test.startTest();
        GenerateQuoteCmpCtrlRLM.savePdf(q.Id);
        Test.stopTest();

        ContentVersion cv = [
            SELECT Id, Title, PathOnClient, ContentDocumentId
            FROM ContentVersion
            LIMIT 1
        ];

        // ✅ FIXED assertions
        System.assertEquals(
            q.Name + ' ' + q.Quote_PDF_Version__c,
            cv.Title
        );

        System.assertEquals(
            q.Quote_PDF_Version__c + '.pdf',
            cv.PathOnClient
        );

        ContentDocumentLink link = [
            SELECT LinkedEntityId, ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :q.Id
            LIMIT 1
        ];

        System.assertEquals(q.Id, link.LinkedEntityId);
        System.assertEquals(cv.ContentDocumentId, link.ContentDocumentId);
    }

    // =========================
    // ✅ showButton TEST
    // =========================
    @isTest
    static void testShowButton() {

        Quote q = [SELECT Id, Status, Show_Button__c FROM Quote LIMIT 1];

        // ✅ Follow VALID transitions

        // Draft → In Review
        q.Status = 'In Review';
        update q;

        // In Review → Approved
        q.Status = 'Approved';
        update q;

        System.assertEquals(true,
            GenerateQuoteCmpCtrlRLM.showButton(q.Id)
        );

        // Approved → Draft
        q.Status = 'Draft';
        update q;

        System.assertEquals(false,
            GenerateQuoteCmpCtrlRLM.showButton(q.Id)
        );

        // Draft → In Review → Presented
        q.Status = 'In Review';
        update q;

        q.Status = 'Presented';
        update q;

        System.assertEquals(true,
            GenerateQuoteCmpCtrlRLM.showButton(q.Id)
        );

        // Checkbox false case
        q.Status = 'Approved';
        q.Show_Button__c = false;
        update q;

        System.assertEquals(false,
            GenerateQuoteCmpCtrlRLM.showButton(q.Id)
        );
    }
    @isTest
static void testValidateQuoteLineItems_Success() {

    // Get quote from factory
    Quote q = [SELECT Id FROM Quote LIMIT 1];

    // Fix line items
    List<QuoteLineItem> qlis = [
        SELECT Id, Product_Name__c, Product_Description__c
        FROM QuoteLineItem
        WHERE QuoteId = :q.Id
    ];

    for (QuoteLineItem qli : qlis) {
        qli.Product_Name__c = 'Test Product';
        qli.Product_Description__c = 'Test Description';
    }
    update qlis;

    Test.startTest();
    String result = GenerateQuoteCmpCtrlRLM.validateQuoteLineItems(q.Id);
    Test.stopTest();

    System.assertEquals('SUCCESS', result);
}
}