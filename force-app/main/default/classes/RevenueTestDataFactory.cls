@isTest
public class RevenueTestDataFactory {
    private static final String DEFAULT_CURRENCY = 'INR';

    public class QuoteResults {
        public Id honeyQuoteId;
        public Id lenelQuoteId;
    }

    @isTest
    public static QuoteResults setupRevenueTestData() {
        QuoteResults qr = new QuoteResults();

        Pricebook2 honeyPB = createPricebook('HONEYWELL Pricebook');
        Pricebook2 lenelPB = createPricebook('Lenel 2 Year Warranty Pricebook');

        Account accHoney = createAccount('Honeywell Customer', 'CUST001', 'TAX123', 'India', honeyPB.Id);
        Account accLenel = createAccount('Lenel Customer', 'CUST002', 'TAX999', 'India', lenelPB.Id);
        Contact cHoney = createContact(accHoney.Id, 'Doe', 'test@example.com', '9999999999');
        Contact cLenel = createContact(accLenel.Id, 'Doe', 'lenel@example.com', '8888888888');

        ensureCurrentQuoteNumber(3570, 1095);

        Opportunity oppHoney = createOpportunity('Honey Opp', accHoney.Id, honeyPB.Id, DEFAULT_CURRENCY);
        Opportunity oppLenel = createOpportunity('Lenel Opp', accLenel.Id, lenelPB.Id, DEFAULT_CURRENCY);

        Quote qtHoney = createQuote('Honey Quote', oppHoney.Id, cHoney.Id, accHoney.Id, 'India', honeyPB.Id, 'Q-001');
        Quote qtLenel = createQuote('Lenel Quote', oppLenel.Id, cLenel.Id, accLenel.Id, 'India', lenelPB.Id, 'Q-002');
        qr.honeyQuoteId = qtHoney.Id;
        qr.lenelQuoteId = qtLenel.Id;

        Product2 honeyProduct = createProduct('Test Product', 'Enterprise', 'TP001');
        Product2 honeySupportProduct = createProduct('Honey Support Product', 'Support', 'HS001');
        Product2 lenelProduct = createProduct('Lenel Annual Product', 'Enterprise', 'LP001');
        Product2 deviceAnnualProduct = createProduct('Device Annual', 'Software', 'DA001');

        ProductSellingModel monthly = createSellingModel('Monthly Fee', 'Evergreen', 1, 'Months');
        ProductSellingModel annual = createSellingModel('Annual Fee', 'Evergreen', 1, 'Annual');

        createProductSellingModelOption(honeyProduct.Id, monthly.Id);
        createProductSellingModelOption(honeySupportProduct.Id, annual.Id);
        createProductSellingModelOption(lenelProduct.Id, annual.Id);
        createProductSellingModelOption(deviceAnnualProduct.Id, annual.Id);

        // --- Customization & ASC Products ---
        Product2 customizationProd = createProduct('Customization', 'Services', 'CUST-001');
        Product2 ascCustomizationProd = createProduct('ASC Customization', 'Services', 'CUST-ASC');
        createProductSellingModelOption(customizationProd.Id, annual.Id);
        createProductSellingModelOption(ascCustomizationProd.Id, annual.Id);
        // ------------------------------------

        PricebookEntry pbeHoney = createPricebookEntry(honeyProduct.Id, honeyPB.Id, monthly.Id, 1000);
        PricebookEntry pbeSupport = createPricebookEntry(honeySupportProduct.Id, honeyPB.Id, annual.Id, 300);
        PricebookEntry pbeLenel = createPricebookEntry(lenelProduct.Id, lenelPB.Id, annual.Id, 2000);
        PricebookEntry pbeDeviceAnnual = createPricebookEntry(deviceAnnualProduct.Id, lenelPB.Id, annual.Id, 200);

        // --- Customization Pricing (0 by default) ---
        createPricebookEntry(customizationProd.Id, honeyPB.Id, annual.Id, 0);
        createPricebookEntry(ascCustomizationProd.Id, honeyPB.Id, annual.Id, 0);
        // --------------------------------------------

        createQuoteLineItem(qtHoney.Id, honeyProduct.Id, pbeHoney.Id, 2, 5000, 10,1);
        createQuoteLineItem(qtLenel.Id, lenelProduct.Id, pbeLenel.Id, 1, 2000, 0,1);
        createQuoteLineItem(qtLenel.Id, deviceAnnualProduct.Id, pbeDeviceAnnual.Id, 1, 200, 0,1);

        return qr;
    }

    public static Pricebook2 createPricebook(String name) {
        Pricebook2 pb = new Pricebook2(Name = name, IsActive = true,RLM_Pricebook__c = true);
        insert pb;
        return pb;
    }

    public static Account createAccount(String name, String custNo, String taxId, String country, Id pricebookId) {
        Account acc = new Account(
            Name = name,
            Customer_Number__c = custNo,
            Tax_ID_Number__c = taxId,
            BillingCountry = country,
            Price_Book_revenue__c = pricebookId
        );
        insert acc;
        return acc;
    }

    public static Contact createContact(Id accountId, String lastName, String email, String phone) {
        Contact c = new Contact(
            LastName = lastName,
            Email = email,
            Phone = phone,
            AccountId = accountId
        );
        insert c;
        return c;
    }

    public static void ensureCurrentQuoteNumber(Integer globalNo, Integer indiaNo) {
        List<currentQuoteNumber__c> existing = [
            SELECT Id FROM currentQuoteNumber__c
            WHERE SetupOwnerId = :UserInfo.getOrganizationId() LIMIT 1
        ];
        if (existing.isEmpty()) {
            insert new currentQuoteNumber__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                currentQuoteNumber__c = globalNo,
                currentQuoteNumberIndia__c = indiaNo
            );
        }
    }

    public static Opportunity createOpportunity(String name, Id accountId, Id pbId, String currencyIso) {
        Opportunity opp = new Opportunity(
            Name = name,
            StageName = 'Prospect',
            CloseDate = System.today().addDays(10),
            CurrencyIsoCode = currencyIso,
            AccountId = accountId,
            Engagement_Model__c = 'Direct',
            Opportunity_tagging__c = 'Enterprise',
            End_Customer__c = accountId,
            Pricebook2Id = pbId
        );
        insert opp;
        return opp;
    }

    public static Quote createQuote(String name, Id oppId, Id contactId, Id accId, String country, Id pbId, String pdfVersion) {
        Quote q = new Quote(
            Name = name,
            OpportunityId = oppId,
            ContactId = contactId,
            QuoteAccountId = accId,
            BillingName = name + ' Billing',
            ShippingName = name + ' Shipping',
            BillingCountry = country,
            ShippingCountry = country,
            Payment_Terms__c = 'Net 30',
            IncoTerms__c = 'FOB',
            Quote_PDF_Version__c = pdfVersion,
            CurrencyIsoCode = DEFAULT_CURRENCY,
            Status = 'Draft',
            Pricebook2Id = pbId
        );
        insert q;
        return q;
    }

    public static Product2 createProduct(String name, String family, String code) {
        Product2 p = new Product2(
            Name = name,
            Family = family,
            ProductCode = code,
            IsActive = true
        );
        insert p;
        return p;
    }

    public static ProductSellingModel createSellingModel(String name, String type, Integer term, String unit) {
        ProductSellingModel sm = new ProductSellingModel(
            Name = name,
            SellingModelType = type,
            PricingTerm = term,
            PricingTermUnit = unit,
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

    public static PricebookEntry createPricebookEntry(Id productId, Id pbId, Id modelId, Decimal price) {
        insert new PricebookEntry(
            Product2Id = productId,
            Pricebook2Id = Test.getStandardPricebookId(),
            UnitPrice = price,
            IsActive = true,
            ProductSellingModelId = modelId,
            CurrencyIsoCode = DEFAULT_CURRENCY
        );

        PricebookEntry pbe = new PricebookEntry(
            Product2Id = productId,
            Pricebook2Id = pbId,
            UnitPrice = price,
            IsActive = true,
            ProductSellingModelId = modelId,
            CurrencyIsoCode = DEFAULT_CURRENCY
        );
        insert pbe;
        return pbe;
    }

    public static QuoteLineItem createQuoteLineItem(Id quoteId, Id productId, Id pbeId, Decimal qty, Decimal unitPrice, Decimal discount, Integer subscriptionTerm) {
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = quoteId,
            Product2Id = productId,
            PricebookEntryId = pbeId,
            Quantity = qty,
            UnitPrice = unitPrice,
            Discount = discount,
            SubscriptionTerm = subscriptionTerm
        );
        insert qli;
        return qli;
    }

    public static Order createOrder(Id quoteId, Id productId, Id pbeId, Decimal qty, Decimal unitPrice, Decimal discount) {
        Order ord = new Order(
            QuoteId = quoteId,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            AccountId = [SELECT QuoteAccountId FROM Quote WHERE Id = :quoteId].QuoteAccountId,
            Pricebook2Id = [SELECT Pricebook2Id FROM Quote WHERE Id = :quoteId].Pricebook2Id,
            CurrencyIsoCode = 'USD'
        );
        insert ord;
        return ord;
    }

    public static ProductRelationshipType createProductRelationshipType(String name) {
        ProductRelationshipType prt = new ProductRelationshipType(Name = name);
        insert prt;
        return prt;
    }
}