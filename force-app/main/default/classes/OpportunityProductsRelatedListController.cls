/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 01-21-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class OpportunityProductsRelatedListController {
    private static final String API_VERSION = 'v65.0';
	@AuraEnabled(cacheable=true)
    public static Map<String, Object> getQuoteLineItems(String opportunityId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // Find the synced Quote for this Opportunity
            List<Quote> syncedQuotes = [
                SELECT Id, Name, OpportunityId, Status , Quote_Award_Status__c
                FROM Quote
                WHERE OpportunityId = :opportunityId
                AND IsSyncing = true
                LIMIT 1
            ];

            System.debug('Synced Quotes : ' + syncedQuotes);
            
            if (syncedQuotes.isEmpty()) {
                result.put('success', true);
                result.put('syncedQuoteId', null);
                // No synced quote means no line items to edit
                result.put('isEditable', false); 
                result.put('quoteLineItems', new List<Map<String, Object>>());
                result.put('totalCount', 0);
                result.put('message', 'No synced quote found for this Opportunity.');
                return result;
            }
            
            Quote syncedQuote = syncedQuotes[0];
            System.debug('Synced Quote : ' + syncedQuote);
            System.debug('Synced Quote Status : ' + syncedQuote.Status);
            Boolean isEditable = (syncedQuote.Status == 'Draft' && syncedQuote.Quote_Award_Status__c == null  || syncedQuote.Status == 'Initial' && syncedQuote.Quote_Award_Status__c == null);
            System.debug('Is Editable : ' + isEditable);
            
            // Query QuoteLineItem records with required fields
            List<QuoteLineItem> qliRecords = [
                SELECT 
                    Id,
                    QuoteId,
                    ParentQuoteLineItemId,
                    Quote.OpportunityId,
                    Quote.Opportunity.Name,
                    Product_Name__c,
                    Product2Id,
                    Product2.Name,
                    Product2.ProductCode,
                    Product2.Family,
                    Product_Description__c,
                    Product2.Type,
                    ListPrice,
                    UnitPrice,
                    Quantity,
                    Subtotal,
                    Discount,
                    NetUnitPrice,
                    TotalPrice,
                    CurrencyIsoCode
                FROM QuoteLineItem
                WHERE QuoteId = :syncedQuote.Id
                ORDER BY SortOrder ASC NULLS LAST, CreatedDate ASC
            ];
            
            // Transform to wrapper format for LWC consumption
            List<Map<String, Object>> lineItems = new List<Map<String, Object>>();
            for (QuoteLineItem qli : qliRecords) {
                Map<String, Object> item = new Map<String, Object>();
                item.put('Id', qli.Id);
                item.put('ParentId', qli.ParentQuoteLineItemId);
                item.put('QuoteId', qli.QuoteId);
                item.put('OpportunityName', qli.Quote.Opportunity.Name);
                item.put('ProductName', qli.Product_Name__c);
                item.put('Product2Id', qli.Product2Id);
                item.put('Product2Name', qli.Product2 != null ? qli.Product2.Name : '');
                item.put('ProductCode', qli.Product2 != null ? qli.Product2.ProductCode : '');
                item.put('ProductFamily', qli.Product2 != null ? qli.Product2.Family : '');
                item.put('ProductDescription', qli.Product_Description__c);
                item.put('ProductType', qli.Product2 != null ? qli.Product2.Type : '');
                item.put('ListPrice', qli.ListPrice);
                item.put('UnitPrice', qli.UnitPrice);
                item.put('Quantity', qli.Quantity);
                item.put('Subtotal', qli.Subtotal);
                item.put('Discount', qli.Discount);
                item.put('NetUnitPrice', qli.NetUnitPrice);
                item.put('TotalPrice', qli.TotalPrice);
                item.put('CurrencyIsoCode', qli.CurrencyIsoCode);
                lineItems.add(item);
            }
            
            result.put('success', true);
            result.put('syncedQuoteId', syncedQuote.Id);
            result.put('isEditable', isEditable);
            result.put('quoteLineItems', lineItems);
            result.put('totalCount', lineItems.size());
            result.put('message', null);
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('syncedQuoteId', null);
            result.put('quoteLineItems', new List<Map<String, Object>>());
            result.put('totalCount', 0);
            result.put('message', 'Error retrieving quote line items: ' + e.getMessage());
        }
        
        return result;
    }
    

    @AuraEnabled
    public static Map<String, Object> updateQuoteLineItem(String lineItemId, String productName, String productDescription, Decimal salesPrice, Decimal quantity, Decimal discount) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // Query the QuoteLineItem to get the QuoteId
            QuoteLineItem qli = [
                SELECT Id, QuoteId
                FROM QuoteLineItem
                WHERE Id = :lineItemId
                LIMIT 1
            ];
            
            // Prepare Fields for Update
            Map<String, Object> fields = new Map<String, Object>();
            fields.put('Product_Name__c', productName);
            fields.put('Product_Description__c', productDescription);
            fields.put('UnitPrice', salesPrice); 
            fields.put('Quantity', quantity);
            fields.put('Discount', discount);

            // Create Transaction Request
            RevenueCloudTransactionService.TransactionRequest req = new RevenueCloudTransactionService.TransactionRequest(
                lineItemId, 
                'PATCH', 
                fields
            );
            
            // Execute Transaction via Service
            RevenueCloudTransactionService.executeTransaction(qli.QuoteId, new List<RevenueCloudTransactionService.TransactionRequest>{ req });
            
            result.put('success', true);
            result.put('message', 'Quote line item updated successfully');
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', 'Error updating quote line item: ' + e.getMessage());
        }
        
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> deleteQuoteLineItem(String lineItemId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // Query to get QuoteId
            QuoteLineItem qli = [SELECT Id, QuoteId FROM QuoteLineItem WHERE Id = :lineItemId LIMIT 1];
            
            // Create Transaction Request
            RevenueCloudTransactionService.TransactionRequest req = new RevenueCloudTransactionService.TransactionRequest(
                lineItemId, 
                'DELETE', 
                null
            );
            
            // Execute Transaction via Service
            RevenueCloudTransactionService.executeTransaction(qli.QuoteId, new List<RevenueCloudTransactionService.TransactionRequest>{ req });
            
            result.put('success', true);
            result.put('message', 'Quote line item deleted successfully.');
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', 'Error deleting quote line item: ' + e.getMessage());
        }
        
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> getBundleConfiguration(String lineItemId, String opportunityId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // 1. Get parent QuoteLineItem
            QuoteLineItem parentQli = [
                SELECT Id, QuoteId, Product2Id, Product_Name__c, Product_Description__c, 
                    ListPrice, CurrencyIsoCode, Product2.Type
                FROM QuoteLineItem
                WHERE Id = :lineItemId
                LIMIT 1
            ];
            
            if (parentQli.Product2.Type != 'Bundle') {
                result.put('success', false);
                result.put('message', 'This product is not a bundle (Type: ' + parentQli.Product2.Type + ').');
                return result;
            }
            
            // 2. Get synced Quote → need Pricebook2Id and Currency
            List<Quote> syncedQuotes = [
                SELECT Id, Pricebook2Id, CurrencyIsoCode
                FROM Quote
                WHERE OpportunityId = :opportunityId
                AND IsSyncing = true
                LIMIT 1
            ];
            
            if (syncedQuotes.isEmpty() || syncedQuotes[0].Pricebook2Id == null) {
                result.put('success', false);
                result.put('message', 'No synced quote or pricebook found.');
                return result;
            }
            
            Id pbId = syncedQuotes[0].Pricebook2Id;
            String quoteCurr = syncedQuotes[0].CurrencyIsoCode;
            
            // 3. Get existing children (to exclude them)
            List<QuoteLineItem> existingChildren = [
                SELECT Id, Product2Id, Product_Name__c, Product_Description__c, 
                    ListPrice, UnitPrice, Quantity, CurrencyIsoCode
                FROM QuoteLineItem
                WHERE ParentQuoteLineItemId = :lineItemId 
                AND QuoteId = :syncedQuotes[0].Id
            ];
            
            Set<Id> existingChildProductIds = new Set<Id>();
            for (QuoteLineItem qli : existingChildren) {
                existingChildProductIds.add(qli.Product2Id);
            }
            
            // 4. Get potential child products via ProductRelatedComponent
            List<ProductRelatedComponent> components = [
                SELECT Id, ChildProductId, ChildProduct.Name, ChildProduct.Description
                FROM ProductRelatedComponent
                WHERE ParentProductId = :parentQli.Product2Id
            ];
            
            // Collect child Product2 Ids we care about (exclude existing)
            Set<Id> potentialChildIds = new Set<Id>();
            for (ProductRelatedComponent comp : components) {
                if (!existingChildProductIds.contains(comp.ChildProductId)) {
                    potentialChildIds.add(comp.ChildProductId);
                }
            }
            
            // 5. Query PricebookEntries for these child products in the quote's pricebook
            Map<Id, PricebookEntry> pbeMap = new Map<Id, PricebookEntry>();
            if (!potentialChildIds.isEmpty()) {
                for (PricebookEntry pbe : [
                    SELECT Product2Id, UnitPrice, CurrencyIsoCode
                    FROM PricebookEntry
                    WHERE Pricebook2Id = :pbId
                    AND Product2Id IN :potentialChildIds
                    // AND CurrencyIsoCode = :quoteCurr   // Uncomment if multi-currency strict match needed
                    LIMIT 10000  // safety, but bundles rarely have > few hundred components
                ]) {
                    pbeMap.put(pbe.Product2Id, pbe);
                }
            }
            
            // 6. Build potentialOptions
            List<Map<String, Object>> potentialOptions = new List<Map<String, Object>>();
            for (ProductRelatedComponent comp : components) {
                Id childId = comp.ChildProductId;
                if (!existingChildProductIds.contains(childId)) {
                    Map<String, Object> pot = new Map<String, Object>();
                    pot.put('ChildProductId', childId);
                    pot.put('ChildProductName', comp.ChildProduct.Name);
                    pot.put('ChildProductDescription', comp.ChildProduct.Description);
                    
                    Decimal listPrice = 0;
                    PricebookEntry pbe = pbeMap.get(childId);
                    if (pbe != null) {
                        listPrice = pbe.UnitPrice;
                        // Optional currency check
                        // if (pbe.CurrencyIsoCode != quoteCurr) { System.debug('Currency mismatch...'); }
                    } else {
                        System.debug('No PricebookEntry for child ' + childId + ' in pricebook ' + pbId);
                    }
                    
                    pot.put('ChildListPrice', listPrice);
                    potentialOptions.add(pot);
                }
            }
            
            // Parent map
            Map<String, Object> parentMap = new Map<String, Object>{
                'ProductName' => parentQli.Product_Name__c,
                'ProductDescription' => parentQli.Product_Description__c,
                'ListPrice' => parentQli.ListPrice,
                'CurrencyIsoCode' => parentQli.CurrencyIsoCode
            };
            
            // Existing children maps
            List<Map<String, Object>> existingMaps = new List<Map<String, Object>>();
            for (QuoteLineItem child : existingChildren) {
                existingMaps.add(new Map<String, Object>{
                    'Id' => child.Id,
                    'Product2Id' => child.Product2Id,
                    'ProductName' => child.Product_Name__c,
                    'ProductDescription' => child.Product_Description__c,
                    'ListPrice' => child.ListPrice,
                    'Quantity' => child.Quantity,
                    'CurrencyIsoCode' => child.CurrencyIsoCode
                });
            }
            
            result.put('success', true);
            result.put('parent', parentMap);
            result.put('existingChildren', existingMaps);
            result.put('potentialOptions', potentialOptions);
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', 'Error retrieving bundle configuration: ' + e.getMessage() + ' | Line: ' + e.getLineNumber());
        }
        
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> saveBundleConfiguration(String quoteId, List<Map<String, Object>> toAdd, List<Map<String, Object>> toUpdate, List<String> toDelete) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            List<RevenueCloudTransactionService.TransactionRequest> requests = new List<RevenueCloudTransactionService.TransactionRequest>();
            
            // For adds
            for (Map<String, Object> addMap : toAdd) {
                Map<String, Object> fields = new Map<String, Object>{
                    'Product2Id' => (String)addMap.get('product2Id'),
                    'Quantity' => (Decimal)addMap.get('quantity'),
                    'ParentQuoteLineItemId' => (String)addMap.get('parentLineItemId')
                    // Add more fields if needed, e.g., UnitPrice if not auto-priced
                };
                //requests.add(new RevenueCloudTransactionService.TransactionRequest(null, 'POST', fields));
            }
            
            // For updates (quantity only for now)
            for (Map<String, Object> updateMap : toUpdate) {
                Map<String, Object> fields = new Map<String, Object>{
                    'Quantity' => (Decimal)updateMap.get('quantity')
                };
                requests.add(new RevenueCloudTransactionService.TransactionRequest((String)updateMap.get('lineItemId'), 'PATCH', fields));
            }
            
            // For deletes
            for (String delId : toDelete) {
                requests.add(new RevenueCloudTransactionService.TransactionRequest(delId, 'DELETE', null));
            }
            
            if (!requests.isEmpty()) {
                RevenueCloudTransactionService.executeTransaction(quoteId, requests);
            }
            
            result.put('success', true);
            result.put('message', 'Bundle saved successfully');
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', 'Error saving bundle: ' + e.getMessage());
        }
        
        return result;
    }

    /**
     * Adds a new child QuoteLineItem to an existing parent (bundle) using Revenue Cloud Place API.
     * Creates the child line + the QuoteLineRelationship in one atomic operation.
     * 
     * Delegates to RevenueCloudTransactionService for centralized handling.
     * Automatically handles Term-Defined vs One-Time products:
     *   - Term-Defined: Includes SubscriptionTerm, StartDate, PeriodBoundary
     *   - One-Time: These fields are explicitly set to null
     * 
     * @param parentQuoteLineId   Existing parent QuoteLineItem Id (the bundle main item)
     * @param product2Id          Product2 Id of the child to add
     * @param pricebookEntryId    Active PricebookEntry Id for the child (optional - resolved if not provided)
     * @param quantity            Quantity for the new child
     * @param startDate           Optional start date (for Term-Defined products)
     * @param endDate             Optional end date (for Term-Defined products)
     * @param periodBoundary      Optional (e.g. 'Anniversary', for Term-Defined products)
     * 
     * @return Map with success, newChildId (if successful), message/error
     */
    @AuraEnabled
    public static Map<String, Object> addChildToBundle(
        String parentQuoteLineId,
        String product2Id,
        String pricebookEntryId,
        Decimal quantity,
        Date startDate,
        Date endDate,
        String periodBoundary
    ) {
        // Delegate to centralized service
        return RevenueCloudTransactionService.addChildToBundle(
            parentQuoteLineId,
            product2Id,
            pricebookEntryId,
            quantity,
            startDate,
            endDate,
            periodBoundary
        );
    }

    /**
     * Adds multiple child QuoteLineItems to an existing parent (bundle) in a single API call.
     * Optimized bulk operation for better performance.
     * 
     * @param requests List of AddChildRequest objects from RevenueCloudTransactionService
     * @return Map with success, newChildIds (List), message/errors
     */
    @AuraEnabled
    public static Map<String, Object> addChildrenToBundle(
        List<RevenueCloudTransactionService.AddChildRequest> requests
    ) {
        return RevenueCloudTransactionService.addChildrenToBundle(requests);
    }

    /**
     * Helper to get Access Token
     */
    // private static String getAccessToken() {
    //     PSTAPI_Config__mdt config = PSTAPI_Config__mdt.getInstance('Default');
    //     if (config == null) {
    //          //throw new RevenueCloudException('PSTAPI Configuration not found.');
    //     }
    //     return PSTAPIService.getAccessToken(config.Client_Id__c, config.Client_Secret__c);
    // }
}