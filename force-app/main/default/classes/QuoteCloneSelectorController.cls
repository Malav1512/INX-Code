/**
 * @description : Quote Clone Selector Controller
 *                Fetches quotes for an Opportunity and delegates clone
 *                to the existing IPQDynamicFieldController logic.
 * @author      : Developer
 **/
public without sharing class QuoteCloneSelectorController {

    /**
     * Returns all Quotes linked to the given Opportunity.
     * Used to populate the quote picker in the modal.
     */
    @AuraEnabled(cacheable=true)
    public static List<QuoteOption> getQuotesForOpportunity(Id opportunityId) {
        if (opportunityId == null) {
            throw new AuraHandledException('Opportunity ID is required.');
        }

        List<QuoteOption> options = new List<QuoteOption>();

        for (Quote q : [
            SELECT Id, Name, IPQ_Sub_Stage__c, IPQ_Number__c, CreatedDate, CurrencyIsoCode
            FROM   Quote
            WHERE  OpportunityId = :opportunityId
            ORDER  BY CreatedDate DESC
        ]) {
            // If the quote has an IPQ but sub-stage is NOT 'Proposal Sent' → skip it
            Boolean hasIpq          = String.isNotBlank(q.IPQ_Number__c);
            Boolean isProposalSent  = q.IPQ_Sub_Stage__c == 'Proposal Sent';
            System.debug('hasIpq==>'+hasIpq);
            System.debug('isProposalSent==>'+isProposalSent);
            if (hasIpq && !isProposalSent) {
                continue; // excluded from picker
            }

            options.add(new QuoteOption(
                q.Id,
                q.Name,
                q.IPQ_Sub_Stage__c,
                q.CurrencyIsoCode,
                q.CreatedDate
            ));
        }

        return options;
    }

    /**
     * Clones the selected quote using the existing
     * IPQDynamicFieldController.cloneQuoteWithIPQSaleMultiSI() with isMultiSI = true.
     *
     * isMultiSI = true  → clones all related objects, keeps sub-stage unchanged.
     * isDraft   = false → standard clone behaviour.
     *
     * baseQuoteFields and ipqFields are built server-side from the source quote
     * so the LWC does not need to know the field list.
     */
    @AuraEnabled
    public static Id cloneSelectedQuote(Id quoteId) {
        if (quoteId == null) throw new AuraHandledException('Quote ID is required.');

        // ── 1. Load active IPQ field API names from metadata ─────────────────
        List<IPQ_Field_Config__mdt> fieldConfigs = [
            SELECT Api__c, Datatype__c
            FROM   IPQ_Field_Config__mdt
            WHERE  isActive__c = true
            AND    Api__c != null
        ];

        Set<String> standardFields = new Set<String>{
            'Id','Name','OpportunityId','Pricebook2Id','Status','Description',
            'ExpirationDate','Expiration_Date__c',  
            'BillingName','BillingStreet','BillingCity',
            'BillingState','BillingPostalCode','BillingCountry',
            'ShippingName','ShippingStreet','ShippingCity','ShippingState',
            'ShippingPostalCode','ShippingCountry','QuoteAccountId',
            'End_Customer__c','CurrencyIsoCode','Notes__c'
        };

        // ── 2. Build dynamic SOQL ─────────────────────────────────────────────
        Set<String> allFields = new Set<String>(standardFields);
        Set<String> ipqApiNames = new Set<String>();

        for (IPQ_Field_Config__mdt fc : fieldConfigs) {
            allFields.add(fc.Api__c);
            if (!standardFields.contains(fc.Api__c)) {
                ipqApiNames.add(fc.Api__c);
            }
        }

        allFields.addAll(new Set<String>{
            'Region__c','Technical_Sales_Owner__c','IPQ_Sub_Stage__c',
            'IPQ_Submitted__c','IPQ_Approval_Submitted__c',
            'Is_Revision_Quote__c','Original_Quote__c',
            'IPQ_Number__c',
            'Additional__c','ContactId','Discount_Display_Type__c',
            'Review_Requested_for__c','Lump_Sum_Discount__c'
        });

        String soql = 'SELECT ' + String.join(new List<String>(allFields), ', ')
                    + ' FROM Quote WHERE Id = :quoteId LIMIT 1';

        SObject srcObj = Database.query(soql);

        // ── Capture key values ────────────────────────────────────────────────
        String originalSubStage  = (String) srcObj.get('IPQ_Sub_Stage__c');
        String originalIPQNumber = (String) srcObj.get('IPQ_Number__c');

        System.debug('Original IPQ_Sub_Stage__c: ' + originalSubStage);
        System.debug('Original IPQ_Number__c: '    + originalIPQNumber);
        System.debug('Notes ==> : '+(String) srcObj.get('Notes__c'));

        Boolean hasIPQ = String.isNotBlank(originalIPQNumber);

        // ══════════════════════════════════════════════════════════════════════
        // CASE 1: Quote HAS an IPQ → use existing clone method (unchanged flow)
        // ══════════════════════════════════════════════════════════════════════
        if (hasIPQ) {
            // ── Build baseQuoteFields ─────────────────────────────────────────
            Map<String, Object> baseQuoteFields = new Map<String, Object>{
                'Name'               => 'Clone ' + (String) srcObj.get('Name'),
                'OpportunityId'      => srcObj.get('OpportunityId'),
                'Pricebook2Id'       => srcObj.get('Pricebook2Id'),
                'Status'             => 'Draft',
                'Description'        => srcObj.get('Description'),
                // 'ExpirationDate'     => srcObj.get('ExpirationDate') != null
                //                             ? String.valueOf(srcObj.get('ExpirationDate')) : null,
                'BillingName'        => srcObj.get('BillingName'),
                'BillingStreet'      => srcObj.get('BillingStreet'),
                'BillingCity'        => srcObj.get('BillingCity'),
                'BillingState'       => srcObj.get('BillingState'),
                'BillingPostalCode'  => srcObj.get('BillingPostalCode'),
                'BillingCountry'     => srcObj.get('BillingCountry'),
                'ShippingName'       => srcObj.get('ShippingName'),
                'ShippingStreet'     => srcObj.get('ShippingStreet'),
                'ShippingCity'       => srcObj.get('ShippingCity'),
                'ShippingState'      => srcObj.get('ShippingState'),
                'ShippingPostalCode' => srcObj.get('ShippingPostalCode'),
                'ShippingCountry'    => srcObj.get('ShippingCountry'),
                'QuoteAccountId'     => srcObj.get('QuoteAccountId'),
                'End_Customer__c'    => srcObj.get('End_Customer__c'),
                'CurrencyIsoCode'    => srcObj.get('CurrencyIsoCode'),
                'Notes__c'           => srcObj.get('Notes__c')
            };

            // ── Conditionally copy expiration dates only if they are in the future ──
            Date today = Date.today();

            Date stdExpDate = (Date) srcObj.get('ExpirationDate');
            if (stdExpDate != null && stdExpDate >= today) {
                baseQuoteFields.put('ExpirationDate', String.valueOf(stdExpDate));
                System.debug('Copying ExpirationDate (future): ' + stdExpDate);
            } else {
                System.debug('Skipping ExpirationDate (null or expired): ' + stdExpDate);
            }

            Date custExpDate = (Date) srcObj.get('Expiration_Date__c');
            if (custExpDate != null && custExpDate >= today) {
                baseQuoteFields.put('Expiration_Date__c', custExpDate);
                System.debug('Copying Expiration_Date__c (future): ' + custExpDate);
            } else {
                System.debug('Skipping Expiration_Date__c (null or expired): ' + custExpDate);
            }

            // ── Build ipqFields ───────────────────────────────────────────────
            Map<String, Object> ipqFields = new Map<String, Object>();
            ipqFields.put('Region__c',                 srcObj.get('Region__c'));
            ipqFields.put('IPQ_Sub_Stage__c',          originalSubStage);
            ipqFields.put('IPQ_Submitted__c',          srcObj.get('IPQ_Submitted__c'));
            ipqFields.put('IPQ_Approval_Submitted__c', srcObj.get('IPQ_Approval_Submitted__c'));
            ipqFields.put('Is_Revision_Quote__c',      srcObj.get('Is_Revision_Quote__c'));
            ipqFields.put('IPQ_Number__c',             originalIPQNumber);

            ipqApiNames.remove('IPQ_Number__c');
            for (String apiName : ipqApiNames) {
                try {
                    ipqFields.put(apiName, srcObj.get(apiName));
                } catch (Exception e) {
                    System.debug('Skipping field ' + apiName + ': ' + e.getMessage());
                }
            }

            // ── Gather content documents ──────────────────────────────────────
            List<Id> contentDocumentIds = new List<Id>();
            for (ContentDocumentLink cdl : [
                SELECT ContentDocumentId
                FROM   ContentDocumentLink
                WHERE  LinkedEntityId = :quoteId
                AND    ContentDocument.FileType != null
            ]) {
                contentDocumentIds.add(cdl.ContentDocumentId);
            }

            // ── Clone via existing method ─────────────────────────────────────
            Id newQuoteId = IPQDynamicFieldController.cloneQuoteWithIPQSaleMultiSI(
                quoteId,
                baseQuoteFields,
                ipqFields,
                contentDocumentIds,
                true,   // isMultiSI
                false,  // isDraft
                null    // adjustedLineItems
            );

            // ── Restore correct sub-stage and IPQ number after clone ──────────
            // cloneQuoteWithIPQSaleMultiSI forces 'Proposal Sent' for isMultiSI=true
            // so we override it back to the original values
            Quote clonedQuote = new Quote(Id = newQuoteId);
            clonedQuote.IPQ_Sub_Stage__c = originalSubStage;
            clonedQuote.IPQ_Number__c    = originalIPQNumber;
            update clonedQuote;

            return newQuoteId;
        }else{

        // ══════════════════════════════════════════════════════════════════════
        // CASE 2: Quote has NO IPQ → clone directly, no IPQ logic at all
        // ══════════════════════════════════════════════════════════════════════
        try {
            // ── Step 1: Build and insert the cloned Quote ─────────────────────
            Quote clonedQuote = new Quote();
            clonedQuote.Name              = 'Clone ' + (String) srcObj.get('Name');
            clonedQuote.OpportunityId     = (Id)     srcObj.get('OpportunityId');
            clonedQuote.Pricebook2Id      = (Id)     srcObj.get('Pricebook2Id');
            clonedQuote.Status            = 'Draft'; // always Draft
            clonedQuote.Description       = (String) srcObj.get('Description');
            clonedQuote.QuoteAccountId    = (Id)     srcObj.get('QuoteAccountId');
            clonedQuote.End_Customer__c   = (Id)     srcObj.get('End_Customer__c');
            clonedQuote.CurrencyIsoCode   = (String) srcObj.get('CurrencyIsoCode');
            clonedQuote.BillingName       = (String) srcObj.get('BillingName');
            clonedQuote.BillingStreet     = (String) srcObj.get('BillingStreet');
            clonedQuote.BillingCity       = (String) srcObj.get('BillingCity');
            clonedQuote.BillingState      = (String) srcObj.get('BillingState');
            clonedQuote.BillingPostalCode = (String) srcObj.get('BillingPostalCode');
            clonedQuote.BillingCountry    = (String) srcObj.get('BillingCountry');
            clonedQuote.ShippingName      = (String) srcObj.get('ShippingName');
            clonedQuote.ShippingStreet    = (String) srcObj.get('ShippingStreet');
            clonedQuote.ShippingCity      = (String) srcObj.get('ShippingCity');
            clonedQuote.ShippingState     = (String) srcObj.get('ShippingState');
            clonedQuote.ShippingPostalCode= (String) srcObj.get('ShippingPostalCode');
            clonedQuote.ShippingCountry   = (String) srcObj.get('ShippingCountry');

            // Copy expiration date safely
            // Object expDate = srcObj.get('ExpirationDate');
            // if (expDate != null) {
            //     clonedQuote.ExpirationDate = Date.valueOf(String.valueOf(expDate));
            // }
            // ── Copy expiration dates only if they are in the future ──
            Date today = Date.today();

            Date stdExpDate = (Date) srcObj.get('ExpirationDate');
            if (stdExpDate != null && stdExpDate >= today) {
                clonedQuote.ExpirationDate = stdExpDate;
                System.debug('Copying ExpirationDate (future): ' + stdExpDate);
            } else {
                System.debug('Skipping ExpirationDate (null or expired): ' + stdExpDate);
            }

            Date custExpDate = (Date) srcObj.get('Expiration_Date__c');
            if (custExpDate != null && custExpDate >= today) {
                clonedQuote.Expiration_Date__c = custExpDate;
                System.debug('Copying Expiration_Date__c (future): ' + custExpDate);
            } else {
                System.debug('Skipping Expiration_Date__c (null or expired): ' + custExpDate);
            }
            clonedQuote.Additional__c            = (String)  srcObj.get('Additional__c');
            clonedQuote.ContactId                = (Id)      srcObj.get('ContactId');
            clonedQuote.Discount_Display_Type__c = (String)  srcObj.get('Discount_Display_Type__c');
            clonedQuote.Review_Requested_for__c  = (String)  srcObj.get('Review_Requested_for__c');
            clonedQuote.Notes__c                 = (String)  srcObj.get('Notes__c');
            
            System.debug('NEw quote notes==>'+clonedQuote.Notes__c);
            insert clonedQuote;
            System.debug('No-IPQ clone inserted: ' + clonedQuote.Id);

            // ── Step 2: Clone Quote Line Items ────────────────────────────────
            List<QuoteLineItem> originalQLIs = [
                SELECT Id, Quantity, UnitPrice, Discount, ListPrice,
                    Product2Id, PricebookEntryId,
                    Product_Description__c, Product_Name__c,
                    Customization_line_item_price__c,
                    Is_Cloned__c, Customization_Line_Item__c,
                    SortOrder,OpportunityLineItemId,
                    Customization_Line_No__c, Customization_Line_Item_Ref__c
                FROM   QuoteLineItem
                WHERE  QuoteId = :quoteId
                ORDER BY SortOrder ASC
            ];

            if (!originalQLIs.isEmpty()) {
                List<QuoteLineItem> newQLIs = new List<QuoteLineItem>();
                for (QuoteLineItem qli : originalQLIs) {
                    QuoteLineItem newQLI = qli.clone(false, true, false, false);
                    newQLI.QuoteId = clonedQuote.Id;
                    newQLIs.add(newQLI);
                }
                insert newQLIs;
                System.debug('Cloned ' + newQLIs.size() + ' Quote Line Items.');
            }

            // ── Step 4: Link attached files ───────────────────────────────────
            List<Id> contentDocumentIds = new List<Id>();
            for (ContentDocumentLink cdl : [
                SELECT ContentDocumentId
                FROM   ContentDocumentLink
                WHERE  LinkedEntityId = :quoteId
                AND    ContentDocument.FileType != null
            ]) {
                contentDocumentIds.add(cdl.ContentDocumentId);
            }

            if (!contentDocumentIds.isEmpty()) {
                IPQDynamicFieldController.linkIPQAttachments(clonedQuote.Id, contentDocumentIds);
                System.debug('Linked ' + contentDocumentIds.size() + ' files to cloned quote.');
            }

            return clonedQuote.Id;

        } catch (Exception e) {
            throw new AuraHandledException('Clone failed: ' + e.getMessage());
        }
    }
    }

    /**
     * Returns basic info needed to validate before showing clone UI.
     * IPQ_Number__c being non-blank means the quote has an IPQ.
     */
    @AuraEnabled(cacheable=true)
    public static QuoteInfo getQuoteInfo(Id quoteId) {
        if (quoteId == null) throw new AuraHandledException('Quote ID is required.');

        Quote q = [
            SELECT Id, Name, IPQ_Sub_Stage__c, IPQ_Number__c
            FROM   Quote
            WHERE  Id = :quoteId
            LIMIT  1
        ];

        return new QuoteInfo(q.IPQ_Sub_Stage__c, q.IPQ_Number__c);
    }

    public class QuoteInfo {
        @AuraEnabled public String subStage;
        @AuraEnabled public String ipqNumber;

        public QuoteInfo(String s, String n) {
            subStage  = s;
            ipqNumber = n;
        }
    }

    // ── Inner wrapper ─────────────────────────────────────────────────────────
    public class QuoteOption {
        @AuraEnabled public Id      id;
        @AuraEnabled public String  name;
        @AuraEnabled public String  subStage;
        @AuraEnabled public String  currencyCode;
        @AuraEnabled public Datetime createdDate;

        public QuoteOption(Id i, String n, String s, String c, Datetime d) {
            id           = i;
            name         = n;
            subStage     = s;
            currencyCode = c;
            createdDate  = d;
        }
    }
}