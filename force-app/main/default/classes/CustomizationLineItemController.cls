/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-08-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public without sharing class CustomizationLineItemController {

    @AuraEnabled(cacheable=true)
    public static List<Customization_Line_Item__c> getLineItems(Id quoteId) {
        return [SELECT Id, Name, Remarks__c, 
        Description__c,Converted__c,
                    Development_Efforts__c, QA_Efforts__c, Documentation_Efforts__c,
                    Other_Efforts__c, Total_Efforts__c, Rates__c, Total__c, Proposal__c, Standard_Rate__c,
                    Tech_Sales_Remarks__c, Engineering_Remarks__c
                FROM Customization_Line_Item__c
                WHERE Quote__c = :quoteId
                ORDER BY CreatedDate];
    }

    @AuraEnabled
    public static void saveLineItems(List<Customization_Line_Item__c> items) {
        upsert items;
    }

    @AuraEnabled
    public static void deleteLineItems(List<Id> itemIds) {
        if (itemIds == null || itemIds.isEmpty()) return;
        delete [SELECT Id FROM Customization_Line_Item__c WHERE Id IN :itemIds];
    }
    /**
         * Renumbers Customization Line Items after a proposal gap is detected.
         * proposalRenumberMap: Map of { oldProposalNumber => newProposalNumber }
         * quoteId: The parent Quote Id
         */
        @AuraEnabled
        public static void renumberProposals(Id quoteId, Map<String, String> proposalRenumberMap) {
            if (quoteId == null || proposalRenumberMap == null || proposalRenumberMap.isEmpty()) {
                return;
            }

            // Fetch only records whose Proposal__c needs to change
            Set<String> oldProposalNumbers = proposalRenumberMap.keySet();

            List<Customization_Line_Item__c> itemsToUpdate = [
                SELECT Id, Proposal__c
                FROM Customization_Line_Item__c
                WHERE Quote__c = :quoteId
                AND Proposal__c IN :oldProposalNumbers
            ];

            for (Customization_Line_Item__c item : itemsToUpdate) {
                String newNumber = proposalRenumberMap.get(item.Proposal__c);
                if (String.isNotBlank(newNumber)) {
                    item.Proposal__c = newNumber;
                }
            }

            if (!itemsToUpdate.isEmpty()) {
                update itemsToUpdate;
            }
        }

@AuraEnabled
public static void sendToTechnicalSales(Id quoteId) {

    if (quoteId == null) {
        throw new AuraHandledException('Quote ID required');
    }

    // ---------------------------------------------------
    // 1. Fetch Quote
    // ---------------------------------------------------
    Quote q = [
        SELECT Id, Name, IPQ_Sub_Stage__c,Technical_Sales_Owner__c
        FROM Quote 
        WHERE Id = :quoteId 
        LIMIT 1
    ];

    // ---------------------------------------------------
    // 2. Update Stage
    // ---------------------------------------------------
    q.IPQ_Sub_Stage__c = 'Proposal Finalization';
    q.IPQ_Track_Date__c = Date.today();
    update q;

    // ---------------------------------------------------
    // 3. Get Users from Groups (REUSABLE METHOD)
    // ---------------------------------------------------
    Set<Id> techUsers = IPQProcessHandler.getUsersFromGroups(
        new Set<String>{'Technical_Sales_User'}
    );

    Set<Id> execUsers = IPQProcessHandler.getUsersFromGroups(
        new Set<String>{'Executive_Review'}
    );

    // ---------------------------------------------------
    // 4. TASK → ONLY Technical Sales
    // ---------------------------------------------------
    List<Task> tasks = new List<Task>();

    if (q.Technical_Sales_Owner__c != null) {
        tasks.add(new Task(
            OwnerId = q.Technical_Sales_Owner__c,
            WhatId = q.Id,
            Subject = 'Proposal Finalization and Submission',
            Status = 'Not Started',
            Priority = 'High',
            ActivityDate = Date.today().addDays(2),
            Description = 'Finalize Proposal and send to Sales Team.'
        ));
    }

    // Insert once
    if (!tasks.isEmpty()) {
        insert tasks;
    }

    // ---------------------------------------------------
    // 5. Email Template
    // ---------------------------------------------------
    EmailTemplate et = [
        SELECT Id 
        FROM EmailTemplate 
        WHERE DeveloperName = 'IPQ_CEO_Providing_Pricing_Template' 
        LIMIT 1
    ];

    // ---------------------------------------------------
    // 6. EMAIL → Technical + Executive Review
    // ---------------------------------------------------
    Set<Id> allRecipients = new Set<Id>();
    allRecipients.addAll(techUsers);
    allRecipients.addAll(execUsers);

    List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

    for (Id userId : allRecipients) {
        mails.add(createMail(userId, q.Id, et.Id));
    }

    if (!mails.isEmpty()) {
        Messaging.sendEmail(mails);
    }
}


    @AuraEnabled
    public static void sendBackToEngineering(Id quoteId, String ceoComment) {

        if (String.isBlank(ceoComment)) {
            throw new AuraHandledException('CEO Comment is mandatory');
        }
        if (quoteId == null) {
            throw new AuraHandledException('Quote ID required');
        }

        // ---------------------------------------------------
        // 1. Fetch Quote
        // ---------------------------------------------------
        Quote q = [
            SELECT Id, Name, IPQ_Sub_Stage__c,IPQ_Engineering_Owner__c,Back_to_Engineering__c
            FROM Quote 
            WHERE Id = :quoteId 
            LIMIT 1
        ];

        q.IPQ_Sub_Stage__c = 'Engineering Estimation';
        q.Back_to_Engineering__c= true;
        q.IPQ_Track_Date__c = Date.today();
        q.CEO_comment__c = ceoComment;
        update q;

        // ---------------------------------------------------
        // 2. Get Users from Groups (REUSABLE METHOD)
        // ---------------------------------------------------
        Set<Id> engUsers = IPQProcessHandler.getUsersFromGroups(
            new Set<String>{'Engineering_Team'}
        );

        Set<Id> techUsers = IPQProcessHandler.getUsersFromGroups(
            new Set<String>{'Technical_Sales_User'}
        );

        Set<Id> execUsers = IPQProcessHandler.getUsersFromGroups(
            new Set<String>{'Executive_Review'}
        );

        // ---------------------------------------------------
        // 3. TASK → ONLY Engineering Team
        // ---------------------------------------------------
        List<Task> tasks = new List<Task>();

        if (q.IPQ_Engineering_Owner__c != null) {
            tasks.add(new Task(
                OwnerId       = q.IPQ_Engineering_Owner__c,
                WhatId        = quoteId,
                Subject       = 'Engineering Estimation - Rescoping Required',
                Status        = 'Not Started',
                Priority      = 'High',
                ActivityDate  = Date.today().addDays(2),
                Description   = 'CEO has sent back the proposal with comments:\n\n' + 
                                ceoComment + 
                                '\n\nPlease update the line items.'
            ));
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }

        // ---------------------------------------------------
        // 4. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_CEO_For_Rescoping_Template' 
            LIMIT 1
        ];

        // ---------------------------------------------------
        // 5. EMAIL → ALL GROUP USERS
        // ---------------------------------------------------
        Set<Id> allRecipients = new Set<Id>();
        allRecipients.addAll(engUsers);
        allRecipients.addAll(techUsers);
        allRecipients.addAll(execUsers);

        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        for (Id userId : allRecipients) {
            mails.add(createMail(userId, quoteId, et.Id));
        }

        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }

        // ---------------------------------------------------
        // 6. Chatter (UNCHANGED)
        // ---------------------------------------------------
        FeedItem fi = new FeedItem(
            ParentId = quoteId, 
            Body = 'CEO Send Back Request:\n\n' + ceoComment
        );
        insert fi;
    }

    @AuraEnabled
    public static void finalizeAndSendToSales(Id quoteId) {
        System.debug('inside finalizeAndSendToSales');
        if (quoteId == null) throw new AuraHandledException('Quote ID is required');

        Quote q = [SELECT Id,Requested_By__c, Name, IPQ_Sub_Stage__c, OwnerId FROM Quote WHERE Id = :quoteId LIMIT 1];

        if (q.IPQ_Sub_Stage__c != 'Proposal Finalization') {
            throw new AuraHandledException('This action is only available when the current stage is "Proposal Finalization".');
        }

        List<Customization_Line_Item__c> items = [
            SELECT Id, Name, 
            Description__c,
                   Development_Efforts__c, QA_Efforts__c,
                   Documentation_Efforts__c, Other_Efforts__c
            FROM Customization_Line_Item__c WHERE Quote__c = :quoteId
        ];

        if (items.isEmpty()) throw new AuraHandledException('No line items found. Please add at least one line item.');

        for (Customization_Line_Item__c item : items) {
            if (String.isBlank(item.Name) || String.isBlank(item.Description__c)) {
                throw new AuraHandledException('All line items must have Name and Description filled.');
            }
            Decimal totalHours = (item.Development_Efforts__c != null ? item.Development_Efforts__c : 0) +
                                 (item.QA_Efforts__c != null ? item.QA_Efforts__c : 0) +
                                 (item.Documentation_Efforts__c != null ? item.Documentation_Efforts__c : 0) +
                                 (item.Other_Efforts__c != null ? item.Other_Efforts__c : 0);
            if (totalHours <= 0) {
                throw new AuraHandledException('All line items must have positive hours/efforts filled.');
            }
        }

        q.IPQ_Sub_Stage__c = 'Proposal Sent';
        q.IPQ_Track_Date__c = date.today();
        update q;

        // ---------------------------------------------------
        // Fetch users (KEEP Requested_By__c validation)
        // ---------------------------------------------------
        if (q.Requested_By__c == null) {
            throw new AuraHandledException('No Sales Owner assigned.');
        }

        // Validate Sales User
        List<User> salesUsers = [
            SELECT Id, Name 
            FROM User 
            WHERE Id = :q.Requested_By__c 
            AND IsActive = true 
            LIMIT 1
        ];

        if (salesUsers.isEmpty()) {
            throw new AuraHandledException('Sales Owner is inactive.');
        }

        User salesUser = salesUsers[0];

        // ---------------------------------------------------
        // 1. TASK → ONLY Requested_By__c (UNCHANGED)
        // ---------------------------------------------------
        insert new Task(
            OwnerId = salesUser.Id,
            WhatId = quoteId,
            Subject = 'Customization Request - Final Review',
            Status = 'Not Started',
            Priority = 'High',
            ActivityDate = Date.today().addDays(2),
            Description = 'Technical Sales has finalized the proposal.\n\nPlease review and present it to the customer.'
        );
        System.debug('Task created');

        // ---------------------------------------------------
        // 2. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Proposal_Sent' 
            LIMIT 1
        ];

        // ---------------------------------------------------
        // 3. Get Technical Sales Group Users
        // ---------------------------------------------------
        Set<Id> techUsers = IPQProcessHandler.getUsersFromGroups(
            new Set<String>{'Technical_Sales_User'}
        );

        // ---------------------------------------------------
        // 4. EMAIL → Requested_By__c + Technical Group
        // ---------------------------------------------------
        Set<Id> allRecipients = new Set<Id>();

        allRecipients.add(q.Requested_By__c); // keep this
        allRecipients.addAll(techUsers);

        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        for (Id userId : allRecipients) {
            System.debug('User Id' +userId);
            if (userId != null) {
                mails.add(createMail(userId, quoteId, et.Id));
            }
        }

        // ---------------------------------------------------
        // 5. Send Emails
        // ---------------------------------------------------
        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
    }

    @AuraEnabled(cacheable=true)
    public static String getIPQStage(Id quoteId) {
        if (quoteId == null) return '';
        Quote q = [SELECT IPQ_Sub_Stage__c FROM Quote WHERE Id = :quoteId LIMIT 1];
        return String.isNotBlank(q.IPQ_Sub_Stage__c) ? q.IPQ_Sub_Stage__c : '';
    }

    
    @AuraEnabled(cacheable=true)
public static List<Map<String, Object>> getCommentHistory(Id quoteId) {
    List<Map<String, Object>> results = new List<Map<String, Object>>();

    if (quoteId == null) return results;

    ConnectApi.FeedElementPage feedPage = ConnectApi.ChatterFeeds.getFeedElementsFromFeed(
        null,
        ConnectApi.FeedType.Record,
        quoteId
    );

    for (ConnectApi.FeedElement element : feedPage.elements) {
        if (element instanceof ConnectApi.FeedItem) {
            ConnectApi.FeedItem fi = (ConnectApi.FeedItem) element;

            Map<String, Object> row = new Map<String, Object>();
            row.put('Id', fi.id);
            row.put('Body', fi.body != null ? fi.body.text : '');
            row.put('CreatedDate', fi.createdDate);
            row.put('CreatedByName', fi.actor != null ? fi.actor.name : '');

            results.add(row);
        }
    }

    return results;
}

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getUserAccess() {
        Map<String, Object> access = new Map<String, Object>();
        
        Id userId = UserInfo.getUserId();
        User u = [SELECT Name, Profile.Name, UserRole.Name FROM User WHERE Id = :userId LIMIT 1];
        
        Boolean isSagar = String.isNotBlank(u.Name) && u.Name.toLowerCase().contains('sagar');
        
        Boolean hasEngineeringPS = [SELECT COUNT() FROM PermissionSetAssignment 
                                    WHERE AssigneeId = :userId AND PermissionSet.Label = 'Engineering user'] > 0;
        
        Boolean hasManagementPS = [SELECT COUNT() FROM PermissionSetAssignment 
                                   WHERE AssigneeId = :userId AND PermissionSet.Label = 'Management'] > 0;
        
        Boolean hasTechnicalSalesPS = [SELECT COUNT() FROM PermissionSetAssignment 
                                       WHERE AssigneeId = :userId AND PermissionSet.Label = 'Technical Sales'] > 0;
          Boolean hasSalesPS = [SELECT COUNT() FROM PermissionSetAssignment 
                                       WHERE AssigneeId = :userId AND PermissionSet.Label = 'Sales'] > 0;

        // NEW: Check for RLM System Admin profile
        Boolean isRLMSystemAdmin = String.isNotBlank(u.Profile.Name) && 
                               (u.Profile.Name == 'RLM System Admin' );
        access.put('profileName', u.Profile.Name);
        access.put('roleName', u.UserRole != null ? u.UserRole.Name : null);
        access.put('isSagar', isSagar);
        access.put('hasEngineeringPS', hasEngineeringPS);
        access.put('hasManagementPS', hasManagementPS);
        access.put('hasTechnicalSalesPS', hasTechnicalSalesPS);
        access.put('haslSalesPS', hasSalesPS);
        access.put('isRLMSystemAdmin', isRLMSystemAdmin);   // ← NEW
        return access;
    }

    // NEW: Helper method to get conversion rate for a currency (integrated from reference)
    @AuraEnabled(cacheable=true)
    public static Decimal getConversionRate(String isoCode) {
        if (String.isBlank(isoCode)) return 1.0;
        try {
            CurrencyType currencyRec = [SELECT ConversionRate FROM CurrencyType WHERE IsoCode = :isoCode LIMIT 1];
            return currencyRec.ConversionRate;
        } catch (Exception e) {
            System.debug('Error fetching conversion rate for ' + isoCode + ': ' + e.getMessage());
            return 1.0; // Default to no conversion if error
        }
    }

    Public static Messaging.SingleEmailMessage createMail(Id userId, Id quoteId, Id templateId) {
        User u = [SELECT Email FROM User WHERE Id = :userId LIMIT 1];
        Contact dummyContact = [SELECT Id FROM Contact LIMIT 1];
        
        OrgWideEmailAddress owea = [
            SELECT Id 
            FROM OrgWideEmailAddress 
            WHERE Address = 'order@invixium.com' 
            LIMIT 1
        ];
        
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setTargetObjectId(dummyContact.Id); 
        mail.setWhatId(quoteId);
        mail.setTreatTargetObjectAsRecipient(false);   
        mail.setToAddresses(new String[] { u.Email });
        mail.setTemplateId(templateId);
        mail.setOrgWideEmailAddressId(owea.Id);
        mail.setSaveAsActivity(false); 
        return mail;
    }


@AuraEnabled
public static void createQuoteLineItemsFromCustomizations(List<Id> customizationIds, Id quoteId) {
    if (customizationIds == null || customizationIds.isEmpty()) {
        throw new AuraHandledException('No customization line items selected.');
    }
    if (quoteId == null) {
        throw new AuraHandledException('Quote ID is required.');
    }

    // Get Quote info
    Quote quote = [
        SELECT Id, Pricebook2Id, CurrencyIsoCode 
        FROM Quote 
        WHERE Id = :quoteId 
        LIMIT 1
    ];
    
    if (quote.Pricebook2Id == null) {
        throw new AuraHandledException('Quote must have a Pricebook assigned.');
    }

    // Get the conversion rate: how many units of quote currency = 1 USD
    Decimal usdToQuoteMultiplier = getImprovedConversionRate(quote.CurrencyIsoCode);

    System.debug('Quote Currency: ' + quote.CurrencyIsoCode);
    System.debug('USD → Quote Multiplier: ' + usdToQuoteMultiplier);

    // "Customization" product & PBE
    Product2 customizationProduct = [
        SELECT Id, Name
        FROM Product2
        WHERE Name = 'Customization' AND IsActive = true AND Type =''
        LIMIT 1
    ];
    if (customizationProduct == null) {
        throw new AuraHandledException('Product "Customization" not found or inactive.');
    }

    PricebookEntry customizationPBE = [
        SELECT Id, UnitPrice
        FROM PricebookEntry
        WHERE Pricebook2Id = :quote.Pricebook2Id
          AND Product2Id = :customizationProduct.Id
          AND CurrencyIsoCode = :quote.CurrencyIsoCode
          AND IsActive = true
        LIMIT 1
    ];
    if (customizationPBE == null) {
        throw new AuraHandledException('No active Pricebook Entry for "Customization" in currency: ' + quote.CurrencyIsoCode);
    }

    // "ASC Customization" product & PBE
    Product2 ascProduct = [
        SELECT Id
        FROM Product2
        WHERE Name = 'ASC Customization' AND IsActive = true AND ConfigureDuringSale =''
        LIMIT 1
    ];
    if (ascProduct == null) {
        throw new AuraHandledException('Product "ASC Customization" not found or inactive.');
    }

    PricebookEntry ascPBE = [
        SELECT Id, UnitPrice
        FROM PricebookEntry
        WHERE Pricebook2Id = :quote.Pricebook2Id
          AND Product2Id = :ascProduct.Id
          AND CurrencyIsoCode = :quote.CurrencyIsoCode
          AND IsActive = true
        LIMIT 1
    ];
    if (ascPBE == null) {
        throw new AuraHandledException('No active Pricebook Entry for "ASC Customization" in currency: ' + quote.CurrencyIsoCode);
    }

    // Selected customizations
    List<Customization_Line_Item__c> customizations = [
        SELECT Id, Description__c, Total__c, Proposal__c, Line_Item_No__c 
        FROM Customization_Line_Item__c
        WHERE Id IN :customizationIds
        ORDER BY CreatedDate ASC, Id ASC
    ];

    // Find highest existing "Customization N" counter on this quote
    List<QuoteLineItem> existingCustomizationQLIs = [
        SELECT Id, Product_Name__c
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
          AND Product2Id = :customizationProduct.Id
    ];

    Integer maxExisting = 0;
    for (QuoteLineItem existing : existingCustomizationQLIs) {
        String pName = existing.Product_Name__c != null ? existing.Product_Name__c.trim() : '';
        if (pName.startsWithIgnoreCase('Customization ')) {
            try {
                Integer num = Integer.valueOf(pName.substringAfter('Customization ').trim());
                if (num > maxExisting) maxExisting = num;
            } catch (Exception ex) { /* skip */ }
        }
    }
    // Calculate ASC Price = 20% of ALL Customization Lines
    Decimal existingCustomizationTotal = 0;

    // Existing Customization QLIs already present on Quote
    List<QuoteLineItem> existingCustomizationAmounts = [
        SELECT Id, UnitPrice
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
        AND Product2Id = :customizationProduct.Id
    ];

    for (QuoteLineItem existingQLI : existingCustomizationAmounts) {
        existingCustomizationTotal += (
            existingQLI.UnitPrice != null
            ? existingQLI.UnitPrice
            : 0
        );
    }

    // Current selected customization total
    Decimal currentBatchTotal = 0;

    for (Customization_Line_Item__c cli : customizations) {
        Decimal usdAmount = cli.Total__c != null ? cli.Total__c : 0;
        Decimal quoteAmount = usdAmount * usdToQuoteMultiplier;

        currentBatchTotal += quoteAmount;
    }

    // Final total
    Decimal finalCustomizationTotal =
        existingCustomizationTotal +
        currentBatchTotal;

    // ASC = 20%
    Decimal ascPrice = finalCustomizationTotal * 0.20;

    // Prepare QuoteLineItems to upsert
    List<QuoteLineItem> qlisToUpsert = new List<QuoteLineItem>();

    // Handle ASC Customization (single line, update if exists)
    List<QuoteLineItem> existingAscQLIs = [
        SELECT Id, UnitPrice, Quantity,Customization_line_item_price__c
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
          AND Product2Id = :ascProduct.Id
        LIMIT 1
    ];

    if (!existingAscQLIs.isEmpty()) {
        QuoteLineItem ascQli = existingAscQLIs[0];
        ascQli.UnitPrice = ascPrice;
        ascQli.Quantity  = 1;
        ascQli.Customization_line_item_price__c=ascPrice;
        qlisToUpsert.add(ascQli);
    } else if (ascPrice > 0) {
        qlisToUpsert.add(new QuoteLineItem(
            QuoteId          = quoteId,
            Product2Id       = ascProduct.Id,
            PricebookEntryId = ascPBE.Id,
            Quantity         = 1,
            UnitPrice        = ascPrice,
            Customization_Line_Item__c = true,
            Customization_line_item_price__c=ascPrice,
            Is_ASC_Line__c = true
        ));
    }

    // Create individual Customization lines with USD → quote conversion
    Integer counter = maxExisting + 1;
    Integer index = 0;
    for (Customization_Line_Item__c cli : customizations) {
        Decimal usdAmount = cli.Total__c != null ? cli.Total__c : 0;
        Decimal quoteAmount = usdAmount * usdToQuoteMultiplier;

        System.debug('Customization USD: ' + usdAmount + ' → ' + quote.CurrencyIsoCode + ': ' + quoteAmount);
         
        qlisToUpsert.add(new QuoteLineItem(
            QuoteId                = quoteId,
            Product2Id             = customizationProduct.Id,
            Product_Name__c        = 'Customization ' + counter,
            PricebookEntryId       = customizationPBE.Id,
            Quantity               = 1,
            UnitPrice              = quoteAmount,
            Customization_line_item_price__c=quoteAmount,
            Product_Description__c = cli.Description__c,
            //Is_Cloned__c           = (index == 0),
            Is_Cloned__c           = false,
            Customization_Line_Item__c = true,
            Customization_Line_Item_Ref__c   = cli.Id,
            Proposal_Number__c               = cli.Proposal__c,
            Customization_Line_No__c         = cli.Line_Item_No__c
        ));
        counter++;
        index++;
    }

    if (qlisToUpsert.isEmpty()) {
        throw new AuraHandledException('No valid Quote Line Items to create/update.');
    }
    upsert qlisToUpsert;
    // Mark selected customizations as converted
    for (Customization_Line_Item__c cli : customizations) {
        cli.Converted__c = true;
    }
    update customizations;

    // ─── Re-sort Customization lines first, ASC last ───
    List<QuoteLineItem> allQLIs = [
        SELECT Id, Product2Id, Product_Name__c, SortOrder
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
        ORDER BY Product_Name__c ASC NULLS LAST
    ];

    List<QuoteLineItem> normalQLIs = new List<QuoteLineItem>();
    List<QuoteLineItem> ascQLIs    = new List<QuoteLineItem>();

    for (QuoteLineItem qli : allQLIs) {
        if (qli.Product2Id == ascProduct.Id) {
            ascQLIs.add(qli);
        } else {
            normalQLIs.add(qli);
        }
    }

    // Clear SortOrders first
    List<QuoteLineItem> toClear = new List<QuoteLineItem>();
    for (QuoteLineItem qli : allQLIs) {
        toClear.add(new QuoteLineItem(Id = qli.Id, SortOrder = null));
    }
    if (!toClear.isEmpty()) {
        update toClear;
    }

    // Re-assign SortOrders
    List<QuoteLineItem> toReorder = new List<QuoteLineItem>();
    Integer sortIndex = 1;
    for (QuoteLineItem qli : normalQLIs) {
        toReorder.add(new QuoteLineItem(Id = qli.Id, SortOrder = sortIndex++));
    }
    for (QuoteLineItem qli : ascQLIs) {
        toReorder.add(new QuoteLineItem(Id = qli.Id, SortOrder = sortIndex++));
    }

    if (!toReorder.isEmpty()) {
        update toReorder;
    }

    System.debug('Processed ' + customizations.size() + ' customizations → ' + qlisToUpsert.size() + ' QuoteLineItems created/updated');
    System.debug('ASC Customization final price: ' + ascPrice);
}
/**
 * Returns the multiplier to convert from corporate currency (usually USD) to the target currency.
 * Tries DatedConversionRate first (if Advanced Currency Management is enabled), then falls back to CurrencyType.
 */
private static Decimal getImprovedConversionRate(String isoCode) {
    if (String.isBlank(isoCode)) {
        return 1.0;
    }

    // Prefer DatedConversionRate (historical/current accurate)
    DatedConversionRate dcr;
    try {
        dcr = [
            SELECT ConversionRate 
            FROM DatedConversionRate 
            WHERE IsoCode = :isoCode 
              AND StartDate <= TODAY 
            ORDER BY StartDate DESC 
            LIMIT 1
        ];
    } catch (QueryException e) {
        // No dated rate → fallback
    }

    if (dcr != null) {
        return dcr.ConversionRate;
    }

    // Fallback to CurrencyType (current rate only)
    CurrencyType ct;
    try {
        ct = [SELECT ConversionRate FROM CurrencyType WHERE IsoCode = :isoCode LIMIT 1];
    } catch (QueryException e) {
        // Still nothing
    }

    if (ct != null) {
        return ct.ConversionRate;
    }

    // Last resort: fail loudly instead of silently using 1.0
    throw new AuraHandledException('No conversion rate found for currency: ' + isoCode);
}
@AuraEnabled
    public static Boolean hasCustomPermission() {
        return FeatureManagement.checkPermission('Revenue_cloud_user');
    }

     @AuraEnabled(cacheable=false)
     public static Quote getQuoteById(String quoteId) {
         try {
             return [
                 SELECT Id, Name, ExpirationDate, Status, Review_Requested_for__c, Additional__c,
                        Lump_Sum_Discount__c, ContactId, BillingName, BillingCountry, BillingStreet,
                        BillingCity, BillingState, BillingPostalCode, ShippingName, ShippingCountry,
                        ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, OpportunityId,
                        AccountId,Pricebook2Id,Opportunity.Name, Account.Name,Pricebook2.Name,QuoteAccountId,IPQ_Sub_Stage__c
                 FROM Quote
                 WHERE Id = :quoteId
                 LIMIT 1
             ];
         } catch (Exception e) {
             throw new AuraHandledException('Error retrieving Quote: ' + e.getMessage());
         }
     }

      @AuraEnabled
 public static Id updateQuote(Map<String, Object> quoteData, Id quoteId) {
     try {
         Quote existingQuote = [SELECT Id, OpportunityId FROM Quote WHERE Id = :quoteId LIMIT 1];
          existingQuote.Name = (String)quoteData.get('Name');
        existingQuote.QuoteAccountId= (Id)quoteData.get('AccountId');
        if(quoteData.get('endCustomerId') != null){
            existingQuote.End_Customer__c=(Id)quoteData.get('endCustomerId');
        }
         existingQuote.ExpirationDate = quoteData.get('ExpirationDate') != null ? Date.valueOf((String)quoteData.get('ExpirationDate')) : null;
         existingQuote.Status = (String)quoteData.get('Status');
         existingQuote.Review_Requested_for__c = (String)quoteData.get('Review_Requested_for__c');
         existingQuote.Additional__c = (String)quoteData.get('Additional__c');
         existingQuote.Lump_Sum_Discount__c = quoteData.get('Lump_Sum_Discount__c') != null ? Boolean.valueOf(quoteData.get('Lump_Sum_Discount__c')) : false;
         existingQuote.ContactId = (Id)quoteData.get('ContactId');
         existingQuote.BillingName = (String)quoteData.get('BillingName');
         existingQuote.BillingCountry = (String)quoteData.get('BillingCountry');
         existingQuote.BillingStreet = (String)quoteData.get('BillingStreet');
         existingQuote.BillingCity = (String)quoteData.get('BillingCity');
         existingQuote.BillingState = (String)quoteData.get('BillingState');
         existingQuote.BillingPostalCode = (String)quoteData.get('BillingPostalCode');
         existingQuote.ShippingName = (String)quoteData.get('ShippingName');
         existingQuote.ShippingCountry = (String)quoteData.get('ShippingCountry');
         existingQuote.ShippingStreet = (String)quoteData.get('ShippingStreet');
         existingQuote.ShippingCity = (String)quoteData.get('ShippingCity');
         existingQuote.ShippingState = (String)quoteData.get('ShippingState');
         existingQuote.ShippingPostalCode = (String)quoteData.get('ShippingPostalCode');
         existingQuote.Pricebook2Id = (String) quoteData.get('Pricebook2Id');
         update existingQuote;
         return existingQuote.Id;
     } catch (Exception e) {
         system.debug('error' + e.getMessage());
         throw new AuraHandledException('Error updating Quote: ' + e.getMessage());
     }
 }
  @AuraEnabled(cacheable=false)
 public static Opportunity getOpportunityDetails(Id opportunityId) {
     try {
         Opportunity opp = [
             SELECT Id, Name, AccountId,
                    Account.Name,End_Customer__c,End_Customer__r.Name,
                    Account.ShippingStreet, Account.ShippingCity, Account.ShippingState,
                    Account.ShippingPostalCode, Account.ShippingCountry,
                    Pricebook2.Id, Pricebook2.Name,CurrencyIsoCode 
             FROM Opportunity
             WHERE Id = :opportunityId
             LIMIT 1
         ];
         return opp;
     } catch (Exception e) {
         throw new AuraHandledException('Error retrieving Opportunity: ' + e.getMessage());
     }
 }


   @AuraEnabled
public static Map<String, Object> createRevenueCloudQuoteLineItemsFromCustomizations(
    List<Id> customizationIds,
    Id quoteId
) {
    if (customizationIds == null || customizationIds.isEmpty()) {
        throw new AuraHandledException('No customization line items selected.');
    }
    if (quoteId == null) {
        throw new AuraHandledException('Quote ID is required.');
    }

    // Fetch minimal Quote details
    Quote q = [
        SELECT Id, Pricebook2Id, CurrencyIsoCode
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
    ];
    if (q.Pricebook2Id == null) {
        throw new AuraHandledException('Quote must have a Pricebook assigned for Revenue Cloud.');
    }

    Decimal usdToQuoteMultiplier = getImprovedConversionRate(q.CurrencyIsoCode);

    // ASC Customization Product
    List<Product2> ascCustProducts = [SELECT Id, Name
                                      FROM Product2
                                      WHERE Name = 'ASC - Customization' AND IsActive = true
                                      LIMIT 1];
    if (ascCustProducts.isEmpty()) {
        throw new AuraHandledException('ASC Customization product not found or inactive.');
    }
    Product2 ascCustProduct = ascCustProducts[0];

    // Robust PBE lookup for ASC
    List<PricebookEntry> ascpbeList = [
        SELECT Id
        FROM PricebookEntry
        WHERE Pricebook2Id = :q.Pricebook2Id
          AND Product2Id = :ascCustProduct.Id
          AND CurrencyIsoCode = :q.CurrencyIsoCode
          AND IsActive = true
        LIMIT 1
    ];
    if (ascpbeList.isEmpty()) {
        throw new AuraHandledException(
            'No active PricebookEntry found for ASC Customization in Pricebook: ' + q.Pricebook2Id +
            ', Currency: ' + q.CurrencyIsoCode
        );
    }
    PricebookEntry asccustPBE = ascpbeList[0];

    // Customization Product
    List<Product2> custProducts = [SELECT Id, Name , Type
        FROM Product2
        WHERE Name = 'Customization' AND IsActive = true AND Type = 'Bundle'];
    if (custProducts.isEmpty()) {
        throw new AuraHandledException('Customization product not found or inactive.');
    }
    Product2 custProduct = custProducts[0];

    // Robust PBE lookup for Customization
    List<PricebookEntry> pbeList = [
        SELECT Id
        FROM PricebookEntry
        WHERE Pricebook2Id = :q.Pricebook2Id
          AND Product2Id = :custProduct.Id
          AND CurrencyIsoCode = :q.CurrencyIsoCode
          AND IsActive = true
        LIMIT 1
    ];
    if (pbeList.isEmpty()) {
        throw new AuraHandledException(
            'No active PricebookEntry found for Customization in Pricebook: ' + q.Pricebook2Id +
            ', Currency: ' + q.CurrencyIsoCode
        );
    }
    PricebookEntry custPBE = pbeList[0];

    // Selected customizations
    List<Customization_Line_Item__c> customizations = [
        SELECT Id, Description__c, Total__c, Proposal__c, Line_Item_No__c 
        FROM Customization_Line_Item__c
        WHERE Id IN :customizationIds
        ORDER BY CreatedDate ASC, Id ASC
    ];

    // === Find highest existing "Customization N" counter (EXACT same logic as original) ===
    List<QuoteLineItem> existingCustomizationQLIs = [
        SELECT Id, Product_Name__c
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
          AND Product2Id = :custProduct.Id
    ];

    Integer maxExisting = 0;
    for (QuoteLineItem existing : existingCustomizationQLIs) {
        String pName = existing.Product_Name__c != null ? existing.Product_Name__c.trim() : '';
        if (pName.startsWithIgnoreCase('Customization ')) {
            try {
                Integer num = Integer.valueOf(pName.substringAfter('Customization ').trim());
                if (num > maxExisting) maxExisting = num;
            } catch (Exception ex) { /* skip invalid names */ }
        }
    }

    // Calculate batch total for ASC price (20% fee - matches original)
    Decimal batchTotal = 0;
    for (Customization_Line_Item__c cli : customizations) {
        batchTotal += (cli.Total__c != null ? cli.Total__c : 0);
    }
    Decimal ascPrice = (batchTotal * 0.20) * usdToQuoteMultiplier;

    // === Handle ASC Customization (single line - update if exists) ===
    List<QuoteLineItem> existingAscQLIs = [
        SELECT Id
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
          AND Product2Id = :ascCustProduct.Id
        LIMIT 1
    ];
    Id existingAscId = existingAscQLIs.isEmpty() ? null : existingAscQLIs[0].Id;

    // === Build line items for PST - with proper counter starting from maxExisting + 1 ===
    List<Map<String, Object>> lineItemsForPST = new List<Map<String, Object>>();
    Integer counter = maxExisting + 1;
    for (Customization_Line_Item__c cli : customizations) {
        Decimal usdAmount = cli.Total__c != null ? cli.Total__c : 0;
        Decimal quoteAmount = (usdAmount * usdToQuoteMultiplier).setScale(2, System.RoundingMode.HALF_UP);

        Map<String, Object> li = new Map<String, Object>{
            'Product2Id'                  => custProduct.Id,
            'PricebookEntryId'            => custPBE.Id,
            'Quantity'                    => 1,
            'Customization_List_Price__c' => quoteAmount,
            'UnitPrice'                   => quoteAmount,
            'Description'                 => cli.Description__c,
            'Product_Name__c'             => 'Customization ' + counter,
            'Product_Description__c'      => cli.Description__c,
            'Customization_Line_Item__c'  => true,
            'SubscriptionTerm'            => null,
            'StartDate'                   => null,
            'EndDate'                     => null,
            'BillingFrequency'            => null,
            'Customization_Line_Item_Ref__c' => cli.Id,
            'Proposal_Number__c'             => cli.Proposal__c,
            'Customization_Line_No__c'       => cli.Line_Item_No__c
        };
        lineItemsForPST.add(li);
        counter++;
    }

    if (lineItemsForPST.isEmpty() && customizations.isEmpty()) {
        throw new AuraHandledException('No valid lines to create.');
    }

    // Call helper (now with full logic mirrored)
    Map<String, Object> result = addCustomizationLinesViaPST(
        quoteId,
        lineItemsForPST,
        customizations,
        customizationIds,
        ascCustProduct.Id,
        asccustPBE.Id,
        existingAscId
    );

    System.debug('Revenue Cloud: Processed ' + customizations.size() + ' customizations → ' + lineItemsForPST.size() + ' lines + ASC');
    System.debug('ASC Customization final price: ' + ascPrice);

    return result;
}

// ─────────────────────────────────────────────────────────────
// Helper - Adds Customization lines + AT MOST ONE ASC line
// ─────────────────────────────────────────────────────────────
private static Map<String, Object> addCustomizationLinesViaPST(
    Id quoteId,
    List<Map<String, Object>> customizationLines,
    List<Customization_Line_Item__c> customizations,
    List<Id> customizationIds,
    Id asccustomizationProductId,
    Id asccustomizationPBEId,
    Id existingAscId          // ← NEW: prevents duplicate ASC
) {
    System.debug('=== Adding ' + customizationLines.size() + ' Customization lines to Quote ' + quoteId + 
                 (existingAscId == null ? ' + 1 ASC' : ' (ASC already exists – skipping)') + ' ===');

    List<Map<String, Object>> records = new List<Map<String, Object>>();

    // 1. Anchor the existing Quote
    records.add(new Map<String, Object>{
        'referenceId' => 'refQuote',
        'record' => new Map<String, Object>{
            'attributes' => new Map<String, Object>{
                'type' => 'Quote',
                'method' => 'PATCH',
                'id' => quoteId
            }
        }
    });

    // 2. Add Individual Customization Lines (always new)
    Integer i = 0;
    for (Map<String, Object> li : customizationLines) {
        Map<String, Object> lineRecord = new Map<String, Object>{
            'referenceId' => 'refQuoteLine' + i,
            'record' => new Map<String, Object>{
                'attributes' => new Map<String, Object>{
                    'type' => 'QuoteLineItem',
                    'method' => 'POST'
                },
                'QuoteId' => quoteId
            }
        };
        Map<String, Object> recordFields = (Map<String, Object>) lineRecord.get('record');
        for (String key : li.keySet()) {
            recordFields.put(key, li.get(key));
        }
        records.add(lineRecord);
        i++;
    }

    // 3. ASC line – ONLY if it does not already exist (exact same “prevent duplicate” behavior as non-RLM)
    if (existingAscId == null && !customizations.isEmpty()) {
        String ascDescription = 'Additional Service Charge for ' + customizations.size() + ' Customization(s)';

        Map<String, Object> ascLine = new Map<String, Object>{
            'referenceId' => 'refASCLine',
            'record' => new Map<String, Object>{
                'attributes' => new Map<String, Object>{
                    'type' => 'QuoteLineItem',
                    'method' => 'POST'
                },
                'QuoteId' => quoteId,
                'Product2Id' => asccustomizationProductId,
                'PricebookEntryId' => asccustomizationPBEId,
                'Quantity' => 1,
                'Description' => ascDescription,
                'Product_Name__c' => 'Additional Service Charge',
                'Customization_Line_Item__c' => true,
                'PeriodBoundary' => 'Anniversary',
                'SubscriptionTerm' => 1,
                'StartDate' => String.valueOf(Date.today()),
                'EndDate' => null,
                'BillingFrequency' => null,
                'Is_ASC_Line__c' => true
            }
        };
        records.add(ascLine);
        System.debug('✅ ASC line will be created (first time)');
    } else if (existingAscId != null) {
        System.debug('✅ ASC already exists on Quote – skipping to prevent duplicate');
    }

    // Final PST Payload
    Map<String, Object> pstPayload = new Map<String, Object>{
        'pricingPref' => 'System',
        'catalogRatesPref' => 'Skip',
        'configurationPref' => new Map<String, Object>{
            'configurationMethod' => 'Skip',
            'configurationOptions' => new Map<String, Object>{
                'validateProductCatalog' => true,
                'validateAmendRenewCancel' => true,
                'executeConfigurationRules' => true,
                'addDefaultConfiguration' => false
            }
        },
        'graph' => new Map<String, Object>{
            'graphId' => 'updateQuote',
            'records' => records
        }
    };

    System.debug('=== FINAL PST PAYLOAD ===');
    System.debug(JSON.serializePretty(pstPayload));

    PSTAPIService.QuotePlacementResponse resp;
    try {
        resp = PSTAPIService.placeQuote(pstPayload);
    } catch (Exception ex) {
        System.debug(LoggingLevel.ERROR, 'PST API Exception: ' + ex.getMessage());
        return new Map<String,Object>{
            'success' => false,
            'quoteId' => quoteId,
            'errors' => ex.getMessage()
        };
    }

    // Mark selected customizations as Converted
    if (!customizationIds.isEmpty()) {
        List<Customization_Line_Item__c> toUpdate = new List<Customization_Line_Item__c>();
        for (Id cid : customizationIds) {
            toUpdate.add(new Customization_Line_Item__c(Id = cid, Converted__c = true));
        }
        update toUpdate;
    }

    Boolean isSuccess = resp != null && resp.isSuccess == true;
    return new Map<String,Object>{
        'success' => isSuccess,
        'quoteId' => quoteId,
        'message' => isSuccess
            ? 'Successfully added ' + customizationLines.size() + ' Customization line(s)' +
              (existingAscId == null && !customizations.isEmpty() ? ' + 1 ASC' : '') + ' to the Quote.'
            : 'PST completed with warnings.',
        'errors' => resp != null ? resp.responseError : null,
        'fullResponse' => resp
    };
}

// CuSTOMIZED LINE ITEM UPDATE MADE BY AMIT ON 16-03-2026

 /**
     * Get all Customization Line Items for a Quote
     */
    @AuraEnabled(cacheable=true)
    public static List<Customization_Line_Item__c> getCustomizationLineItems(Id quoteId) {
        try {
            return [
                SELECT Id, Name, Proposal__c, Quote__c, 
                       Description__c,Development_Efforts__c, 
                       Documentation_Efforts__c, QA_Efforts__c, 
                       Other_Efforts__c, Total_Efforts__c,
                       Rates__c, Total__c, Remarks__c,
                       Timeline__c, Additional_License__c, 
                       Onsite_Visit__c, Remote_Config__c, Notes__c,
                       Tech_Sales_Remarks__c, Engineering_Remarks__c
                FROM Customization_Line_Item__c
                WHERE Quote__c = :quoteId
                ORDER BY Proposal__c, Name
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching line items: ' + e.getMessage());
        }
    }
    
    /**
     * Save finalization data to Customization Line Items
     */
    @AuraEnabled
    public static void saveFinalizationData(Id quoteId, String finalizationDataJSON) {
        try {
            // Parse the JSON data
            List<FinalizationWrapper> finalizationDataList = 
                (List<FinalizationWrapper>) JSON.deserialize(
                    finalizationDataJSON, 
                    List<FinalizationWrapper>.class
                );
            
            // Collect all line item IDs
            Set<Id> allLineItemIds = new Set<Id>();
            for (FinalizationWrapper wrapper : finalizationDataList) {
                allLineItemIds.addAll(wrapper.lineItemIds);
            }
            
            // Query existing line items
            Map<Id, Customization_Line_Item__c> lineItemMap = new Map<Id, Customization_Line_Item__c>([
                SELECT Id, Proposal__c
                FROM Customization_Line_Item__c
                WHERE Id IN :allLineItemIds
            ]);
            
            // List to hold line items to update
            List<Customization_Line_Item__c> lineItemsToUpdate = new List<Customization_Line_Item__c>();
            
            // Update line items based on proposal
            for (FinalizationWrapper wrapper : finalizationDataList) {
                for (Id lineItemId : wrapper.lineItemIds) {
                    Customization_Line_Item__c lineItem = lineItemMap.get(lineItemId);
                    if (lineItem != null) {
                        lineItem.Timeline__c = wrapper.timeline;
                        lineItem.Additional_License__c = wrapper.additionalLicense;
                        lineItem.Onsite_Visit__c = wrapper.onsiteVisit;
                        lineItem.Remote_Config__c = wrapper.remoteConfig;
                        lineItem.Notes__c = wrapper.notes;
                        
                        lineItemsToUpdate.add(lineItem);
                    }
                }
            }
            
            // Update all line items
            if (!lineItemsToUpdate.isEmpty()) {
                update lineItemsToUpdate;
            }
            
            // Optionally: Update Quote status or call additional logic
            //updateQuoteStatus(quoteId);
            finalizeAndSendToSales(quoteId);
            
        } catch (Exception e) {
            throw new AuraHandledException('Error saving finalization data: ' + e.getMessage());
        }
    }
    
    /**
     * Update Quote status after finalization
     */
    private static void updateQuoteStatus(Id quoteId) {
        try {
            Quote quoteRecord = [SELECT Id, Status FROM Quote WHERE Id = :quoteId LIMIT 1];
            
            // Update status to indicate finalization
            quoteRecord.IPQ_Sub_Stage__c = 'Proposal Sent'; // Or whatever status you use
            
            update quoteRecord;
            
        } catch (Exception e) {
            System.debug('Error updating quote status: ' + e.getMessage());
            // Don't throw here - this is optional
        }
    }
    
    /**
     * Wrapper class for finalization data
     */
    public class FinalizationWrapper {
        @AuraEnabled public String proposalNumber { get; set; }
        @AuraEnabled public List<Id> lineItemIds { get; set; }
        @AuraEnabled public String timeline { get; set; }
        @AuraEnabled public String additionalLicense { get; set; }
        @AuraEnabled public Boolean onsiteVisit { get; set; }
        @AuraEnabled public Boolean remoteConfig { get; set; }
        @AuraEnabled public String notes { get; set; }
    }

}