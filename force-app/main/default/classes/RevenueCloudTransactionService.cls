/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 01-19-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class RevenueCloudTransactionService {

    private static final String API_VERSION = 'v65.0';
    private static final Integer MAX_RETRIES = 5; // Max retry attempts for locking errors
    private static final Integer RETRY_DELAY_MS = 2000; // Initial delay in ms, will exponential backoff
    private static final String BASE_ENDPOINT =
    'callout:RLM_API_Call/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';
    
    // Cached ProductRelationshipTypeId (queried once per transaction)
    private static Id cachedProductRelationshipTypeId;
    
    // Exception class
    public class RevenueCloudException extends Exception {}

    /**
     * Inner class for update/delete transaction requests
     */
    public class TransactionRequest {
        public String recordId;
        public String method; // PATCH or DELETE
        public Map<String, Object> fields;

        public TransactionRequest(String recordId, String method, Map<String, Object> fields) {
            this.recordId = recordId;
            this.method = method;
            this.fields = fields;
        }
    }

    /**
     * Inner class for add child requests - supports Term-Defined and One-Time products
     */
    public class AddChildRequest {
        @AuraEnabled public String parentQuoteLineId { get; set; }
        @AuraEnabled public String parentProduct2Id { get; set; }
        @AuraEnabled public String childProduct2Id { get; set; }
        @AuraEnabled public String pricebookEntryId { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public Date startDate { get; set; }
        @AuraEnabled public Date endDate { get; set; }
        @AuraEnabled public Integer subscriptionTerm { get; set; }
        @AuraEnabled public String periodBoundary { get; set; }
        
        public AddChildRequest() {}
        
        public AddChildRequest(String parentQLI, String parentProd, String childProd, Decimal qty) {
            this.parentQuoteLineId = parentQLI;
            this.parentProduct2Id = parentProd;
            this.childProduct2Id = childProd;
            this.quantity = qty;
        }
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ADD CHILDREN TO BUNDLE - Optimized Bulk Operation
    // ═══════════════════════════════════════════════════════════════════════════════

    /**
     * Adds multiple child QuoteLineItems to an existing bundle parent in a single API call.
     * Handles Term-Defined vs One-Time products automatically:
     *   - Term-Defined: Includes SubscriptionTerm, StartDate, PeriodBoundary
     *   - One-Time: These fields are explicitly set to null
     * 
     * Optimizations:
     *   - Bulk query for ProductRelatedComponent IDs
     *   - Bulk query for PricebookEntry selling models
     *   - Single API call for all children + relationships
     *   - Dynamic ProductRelationshipTypeId query (cached)
     * 
     * @param requests List of AddChildRequest objects
     * @return Map with success, newChildIds (List), message/errors
     */
    @AuraEnabled
    public static Map<String, Object> addChildrenToBundle(List<AddChildRequest> requests) {
        Map<String, Object> result = new Map<String, Object>();
        result.put('success', false);
        result.put('newChildIds', new List<String>());

        try {
            if (requests == null || requests.isEmpty()) {
                throw new AuraHandledException('No child products to add');
            }

            // Validate first request has parent info
            AddChildRequest firstReq = requests[0];
            if (String.isBlank(firstReq.parentQuoteLineId)) {
                throw new AuraHandledException('Parent QuoteLineItem ID is required');
            }

            // Step 1: Get QuoteId from parent line item
            QuoteLineItem parentLine = [
                SELECT QuoteId, Quote.Pricebook2Id, Quote.CurrencyIsoCode, Product2Id
                FROM QuoteLineItem 
                WHERE Id = :firstReq.parentQuoteLineId 
                LIMIT 1
            ];
            String quoteId = parentLine.QuoteId;
            Id pricebookId = parentLine.Quote.Pricebook2Id;
            String currencyCode = parentLine.Quote.CurrencyIsoCode;
            Id parentProduct2Id = parentLine.Product2Id;

            // Step 2: Bulk collect Product2Ids for queries
            Set<Id> childProduct2Ids = new Set<Id>();
            Set<Id> pricebookEntryIds = new Set<Id>();
            
            for (AddChildRequest req : requests) {
                if (String.isNotBlank(req.childProduct2Id)) {
                    childProduct2Ids.add(Id.valueOf(req.childProduct2Id));
                }
                if (String.isNotBlank(req.pricebookEntryId)) {
                    pricebookEntryIds.add(Id.valueOf(req.pricebookEntryId));
                }
                // Use parent product from first request if not specified
                if (String.isBlank(req.parentProduct2Id)) {
                    req.parentProduct2Id = String.valueOf(parentProduct2Id);
                }
            }

            // Step 3: Bulk query ProductRelatedComponent for all parent-child pairs
            Map<String, Id> productRelatedComponentMap = getProductRelatedComponentIds(parentProduct2Id, childProduct2Ids);
            System.debug('productRelatedComponentMap' +productRelatedComponentMap);

            // Step 4: Bulk query PricebookEntries with SellingModel
            Map<Id, PricebookEntry> pbeMap = getPricebookEntriesWithSellingModel(
                childProduct2Ids, pricebookId, currencyCode
            );
            System.debug('pbeMap' +pbeMap);

            // Step 5: Get ProductRelationshipTypeId (cached query)
            Id productRelationshipTypeId = getProductRelationshipTypeId();
            System.debug('productRelationshipTypeId' +productRelationshipTypeId);

            // Step 6: Build the API graph with all children
            List<Object> graphRecords = new List<Object>();

            // Quote anchor node
            graphRecords.add(new Map<String, Object>{
                'referenceId' => 'refQuote',
                'record' => new Map<String, Object>{
                    'attributes' => new Map<String, Object>{
                        'method' => 'PATCH',
                        'type' => 'Quote',
                        'id' => quoteId
                    }
                }
            });

            // Build child line items and relationships
            Integer childIndex = 0;
            for (AddChildRequest req : requests) {
                Id childProd2Id = Id.valueOf(req.childProduct2Id);
                
                // Get or resolve PricebookEntry
                PricebookEntry pbe = pbeMap.get(childProd2Id);
                if (pbe == null) {
                    throw new AuraHandledException('No active PricebookEntry found for product: ' + req.childProduct2Id);
                }
                
                String sellingModel = pbe.ProductSellingModel?.SellingModelType;
                System.debug('sellingModel' +sellingModel);
                Boolean isOneTime = (sellingModel == 'OneTime');

                // Build child QLI record
                Map<String, Object> childRecord = new Map<String, Object>{
                    'QuoteId' => '@{refQuote.id}',
                    'Product2Id' => req.childProduct2Id,
                    'PricebookEntryId' => pbe.Id,
                    'Quantity' => req.quantity != null ? req.quantity : 1
                };

                // Handle Term-Defined vs One-Time fields
                if (isOneTime) {
                    // One-Time: Explicitly null subscription fields
                    childRecord.put('SubscriptionTerm', null);
                    childRecord.put('StartDate', null);
                    childRecord.put('EndDate', null);
                    childRecord.put('PeriodBoundary', null);
                } else {
                    // Term-Defined/Evergreen: Include subscription fields
                    Integer term = (req.subscriptionTerm != null) ? req.subscriptionTerm : 1;
                    childRecord.put('SubscriptionTerm', term);
                    
                    Date startDt = (req.startDate != null) ? req.startDate : Date.today();
                    childRecord.put('StartDate', startDt);

                    if (req.endDate != null) {
                        childRecord.put('EndDate', req.endDate);
                    }
                    String periodBoundary = (req.periodBoundary != null) ? req.periodBoundary : 'Anniversary';                    
                    childRecord.put('PeriodBoundary', periodBoundary);
                    
                }

                childRecord.put('attributes', new Map<String, Object>{
                    'type' => 'QuoteLineItem',
                    'method' => 'POST'
                });

                String childRefId = 'refQuoteLine' + childIndex;
                graphRecords.add(new Map<String, Object>{
                    'referenceId' => childRefId,
                    'record' => childRecord
                });

                // Build relationship record
                String prcKey = String.valueOf(parentProduct2Id) + '_' + req.childProduct2Id;
                Id productRelatedComponentId = productRelatedComponentMap.get(prcKey);

                Map<String, Object> relationshipRecord = new Map<String, Object>{
                    'attributes' => new Map<String, Object>{
                        'type' => 'QuoteLineRelationship',
                        'method' => 'POST'
                    },
                    'ProductRelationshipTypeId' => productRelationshipTypeId,
                    'ProductRelatedComponentId' => productRelatedComponentId,
                    'MainQuoteLineId' => req.parentQuoteLineId,
                    'AssociatedQuoteLineId' => '@{' + childRefId + '.id}',
                    'AssociatedQuoteLinePricing' => 'NotIncludedInBundlePrice'
                };

                graphRecords.add(new Map<String, Object>{
                    'referenceId' => 'refRelationship' + childIndex,
                    'record' => relationshipRecord
                });

                childIndex++;
            }

            // Step 7: Build full request body
            Map<String, Object> requestBody = new Map<String, Object>{
                'pricingPref' => 'Force',
                'catalogRatesPref' => 'Skip',
                'configurationPref' => new Map<String, Object>{
                    'configurationMethod' => 'Force',
                    'configurationOptions' => new Map<String, Object>{
                        'validateProductCatalog' => true,
                        'validateAmendRenewCancel' => true,
                        'executeConfigurationRules' => true,
                        'addDefaultConfiguration' => true
                    }
                },
                'graph' => new Map<String, Object>{
                    'graphId' => 'addChildrenToBundle',
                    'records' => graphRecords
                }
            };

            System.debug('Request Body ' + JSON.serialize(requestBody));

            // Step 8: Execute API call with retry logic
            // String responseBody = executeWithRetry(requestBody);

            // DIRECT UPDATE FOR TESTING
            //String endpoint = URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';
            //String endpoint = 'callout:RLM_API_Call/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';
            String responseBody = sendRequest(BASE_ENDPOINT, 'POST', JSON.serialize(requestBody));

             // Check for API-level errors
             Map<String, Object> responseMapCheck = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
            
             if (responseMapCheck.containsKey('isSuccess') && !(Boolean)responseMapCheck.get('isSuccess')) {
                 List<Object> errors = (List<Object>) responseMapCheck.get('errorResponse');
                 if (errors != null && !errors.isEmpty()) {
                     Map<String, Object> firstError = (Map<String, Object>) errors[0];
                     String message = (String) firstError.get('message');
                     throw new RevenueCloudException('API Error: ' + message);
                 }
             }
            
            // Step 9: Parse response and extract new child IDs
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
            List<String> newChildIds = new List<String>();
            
            if (responseMap.containsKey('graph')) {
                Map<String, Object> graphResult = (Map<String, Object>) responseMap.get('graph');
                if (graphResult.containsKey('records')) {
                    List<Object> recordResults = (List<Object>) graphResult.get('records');
                    for (Object recObj : recordResults) {
                        Map<String, Object> rec = (Map<String, Object>) recObj;
                        String refId = (String) rec.get('referenceId');
                        if (refId != null && refId.startsWith('refQuoteLine')) {
                            String newId = (String) rec.get('id');
                            if (String.isNotBlank(newId)) {
                                newChildIds.add(newId);
                            }
                        }
                    }
                }
            }

            result.put('success', true);
            result.put('newChildIds', newChildIds);
            result.put('message', 'Successfully added ' + newChildIds.size() + ' child product(s)');

        } catch (Exception e) {
            result.put('message', 'Error adding children: ' + e.getMessage());
            System.debug('Exception in addChildrenToBundle: ' + e.getStackTraceString());
        }

        return result;
    }

    /**
     * Single child convenience method - delegates to bulk method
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
        AddChildRequest req = new AddChildRequest();
        req.parentQuoteLineId = parentQuoteLineId;
        req.childProduct2Id = product2Id;
        req.pricebookEntryId = pricebookEntryId;
        req.quantity = quantity;
        req.startDate = startDate;
        req.endDate = endDate;
        req.periodBoundary = periodBoundary;

        Map<String, Object> result = addChildrenToBundle(new List<AddChildRequest>{ req });
        
        // Extract single child ID for backward compatibility
        List<String> newIds = (List<String>) result.get('newChildIds');
        if (newIds != null && !newIds.isEmpty()) {
            result.put('newChildId', newIds[0]);
        }
        
        return result;
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // HELPER METHODS
    // ═══════════════════════════════════════════════════════════════════════════════

    /**
     * Bulk query ProductRelatedComponent IDs for parent-child pairs
     * Returns Map with key format: "parentProduct2Id_childProduct2Id"
     */
    public static Map<String, Id> getProductRelatedComponentIds(Id parentProduct2Id, Set<Id> childProduct2Ids) {
        Map<String, Id> result = new Map<String, Id>();
        
        if (parentProduct2Id == null || childProduct2Ids == null || childProduct2Ids.isEmpty()) {
            return result;
        }

        for (ProductRelatedComponent prc : [
            SELECT Id, ParentProductId, ChildProductId
            FROM ProductRelatedComponent
            WHERE ParentProductId = :parentProduct2Id
              AND ChildProductId IN :childProduct2Ids
        ]) {
            String key = String.valueOf(prc.ParentProductId) + '_' + String.valueOf(prc.ChildProductId);
            result.put(key, prc.Id);
        }

        return result;
    }

    /**
     * Bulk query PricebookEntries with SellingModel for products
     * Returns Map keyed by Product2Id
     */
    public static Map<Id, PricebookEntry> getPricebookEntriesWithSellingModel(
        Set<Id> product2Ids, 
        Id pricebookId, 
        String currencyCode
    ) {
        Map<Id, PricebookEntry> result = new Map<Id, PricebookEntry>();
        
        if (product2Ids == null || product2Ids.isEmpty()) {
            return result;
        }

        for (PricebookEntry pbe : [
            SELECT Id, Product2Id, ProductSellingModelId, ProductSellingModel.SellingModelType
            FROM PricebookEntry
            WHERE Product2Id IN :product2Ids
              AND Pricebook2Id = :pricebookId
              AND CurrencyIsoCode = :currencyCode
              AND IsActive = true
        ]) {
            // Use first PBE found per product (can be enhanced to match specific selling model)
            if (!result.containsKey(pbe.Product2Id)) {
                result.put(pbe.Product2Id, pbe);
            }
        }

        return result;
    }

    /**
     * Get ProductRelationshipTypeId (cached per transaction)
     * Queries the standard "Component" relationship type
     */
    public static Id getProductRelationshipTypeId() {
        if (cachedProductRelationshipTypeId != null) {
            return cachedProductRelationshipTypeId;
        }

        List<ProductRelationshipType> types = [
            SELECT Id 
            FROM ProductRelationshipType 
            WHERE Name = 'Bundle to Bundle Component Relationship'
            LIMIT 1
        ];

        if (!types.isEmpty()) {
            cachedProductRelationshipTypeId = types[0].Id;
        }

        return cachedProductRelationshipTypeId;
    }

    /**
     * Get SellingModelType for a single PricebookEntry
     */
    public static String getSellingModelType(Id pricebookEntryId) {
        if (pricebookEntryId == null) return null;

        try {
            PricebookEntry pbe = [
                SELECT ProductSellingModel.SellingModelType
                FROM PricebookEntry
                WHERE Id = :pricebookEntryId
                LIMIT 1
            ];
            return pbe.ProductSellingModel?.SellingModelType;
        } catch (Exception ex) {
            System.debug('⚠ Selling Model lookup failed: ' + ex.getMessage());
            return null;
        }
    }

    /**
     * Execute API call with retry logic for UNABLE_TO_LOCK_ROW errors
     */
    private static String executeWithRetry(Map<String, Object> requestBody) {
        //String endpoint = URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';
        
        Integer attempt = 0;
        Exception lastException;

        while (attempt < MAX_RETRIES) {
            attempt++;
            try {
                String responseBody = sendRequest(BASE_ENDPOINT, 'POST', JSON.serialize(requestBody));
                
                // Check for API-level errors
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                
                if (responseMap.containsKey('isSuccess') && !(Boolean)responseMap.get('isSuccess')) {
                    List<Object> errors = (List<Object>) responseMap.get('errorResponse');
                    if (errors != null && !errors.isEmpty()) {
                        Map<String, Object> firstError = (Map<String, Object>) errors[0];
                        String errorCode = (String) firstError.get('errorCode');
                        String message = (String) firstError.get('message');
                        
                        if (errorCode == 'UNABLE_TO_LOCK_ROW') {
                            throw new RevenueCloudException('UNABLE_TO_LOCK_ROW: ' + message);
                        }
                        throw new RevenueCloudException('API Error: ' + message);
                    }
                }
                
                return responseBody;
                
            } catch (RevenueCloudException e) {
                lastException = e;
                if (e.getMessage().contains('UNABLE_TO_LOCK_ROW')) {
                    Integer delay = RETRY_DELAY_MS * (Integer)Math.pow(2, attempt - 1);
                    delayWithLoop(delay);
                    System.debug('Retry attempt ' + attempt + ' after LOCK error');
                } else {
                    throw e;
                }
            }
        }

        throw lastException != null ? lastException : new RevenueCloudException('Max retries exceeded');
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // EXISTING METHODS (Update/Delete)
    // ═══════════════════════════════════════════════════════════════════════════════

    /**
     * Main method to execute a transaction (Update/Delete) via Revenue Cloud Place API
     * With retry logic for UNABLE_TO_LOCK_ROW errors.
     */
    public static void executeTransaction(String quoteId, List<TransactionRequest> requests) {
        Integer attempt = 0;
        Boolean success = false;
        Exception lastException;

        while (!success && attempt < MAX_RETRIES) {
            attempt++;
            try {
                updateSalesTransaction(quoteId, requests);
                success = true;
                System.debug('Sales Transaction executed successfully on attempt ' + attempt);
            } catch (RevenueCloudException e) {
                lastException = e;
                String errorMessage = e.getMessage().toUpperCase();
                if (errorMessage.contains('UNABLE_TO_LOCK_ROW')) {
                    Integer delay = RETRY_DELAY_MS * (Integer)Math.pow(2, attempt - 1);
                    delayWithLoop(delay);
                    System.debug('Retrying due to UNABLE_TO_LOCK_ROW error. Attempt: ' + attempt + ', Delay: ' + delay + 'ms');
                } else {
                    throw e;
                }
            }
        }

        if (!success) {
            throw lastException;
        }
    }

    /**
     * Simulate a delay in Apex using a loop
     */
    private static void delayWithLoop(Integer milliseconds) {
        Long startTime = DateTime.now().getTime();
        while (DateTime.now().getTime() - startTime < milliseconds) {
            // Empty loop to burn time
        }
    }

    /**
     * Call Sales Transaction Place API for update/delete operations
     */
    private static void updateSalesTransaction(String quoteId, List<TransactionRequest> requests) {
        //String endpoint = URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';
        
        Map<String, Object> requestBody = new Map<String, Object>();
        requestBody.put('pricingPref', 'Force');
        requestBody.put('catalogRatesPref', 'Skip');
        
        Map<String, Object> configOptions = new Map<String, Object>();
        configOptions.put('validateProductCatalog', true);
        configOptions.put('validateAmendRenewCancel', true);
        configOptions.put('executeConfigurationRules', true);
        configOptions.put('addDefaultConfiguration', true);
        
        Map<String, Object> configPref = new Map<String, Object>();
        configPref.put('configurationMethod', 'Force'); 
        configPref.put('configurationOptions', configOptions);
        requestBody.put('configurationPref', configPref);
        
        Map<String, Object> graph = new Map<String, Object>();
        graph.put('graphId', 'updateQuoteTransaction');
        
        List<Object> records = new List<Object>();
        
        // Quote anchor
        records.add(new Map<String, Object>{
            'referenceId' => 'refQuote',
            'record' => new Map<String, Object>{
                'attributes' => new Map<String, Object>{
                    'method' => 'PATCH',
                    'type' => 'Quote',
                    'id' => quoteId
                }
            }
        });
        
        // Process requests
        Integer i = 0;
        for (TransactionRequest req : requests) {
            Map<String, Object> recordMap = new Map<String, Object>{
                'attributes' => new Map<String, Object>{
                    'type' => 'QuoteLineItem',
                    'id' => req.recordId,
                    'method' => req.method
                }
            };
            
            if (req.method == 'PATCH' && req.fields != null) {
                for (String fieldName : req.fields.keySet()) {
                    recordMap.put(fieldName, req.fields.get(fieldName));
                }
            }
            
            records.add(new Map<String, Object>{
                'referenceId' => 'refReq' + i,
                'record' => recordMap
            });
            i++;
        }
        
        graph.put('records', records);
        requestBody.put('graph', graph);
        
        System.debug('Request: ' + JSON.serialize(requestBody));
        String responseBody = sendRequest(BASE_ENDPOINT, 'POST', JSON.serialize(requestBody));
        System.debug('Response: ' + responseBody);
        
        Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
        
        if (responseMap.containsKey('isSuccess') && !(Boolean)responseMap.get('isSuccess')) {
            List<Object> errorResponses = (List<Object>)responseMap.get('errorResponse');
            if (errorResponses != null && !errorResponses.isEmpty()) {
                Map<String, Object> firstError = (Map<String, Object>)errorResponses[0];
                String errorCode = (String)firstError.get('errorCode');
                String message = (String)firstError.get('message');
                if (errorCode == 'UNABLE_TO_LOCK_ROW') {
                    throw new RevenueCloudException('UNABLE_TO_LOCK_ROW: ' + message);
                } else {
                    throw new RevenueCloudException('Sales Transaction API Failed: ' + responseBody);
                }
            } else {
                throw new RevenueCloudException('Sales Transaction API Failed: ' + responseBody);
            }
        }
    }

    /**
     * Helper to send HTTP Request
     */
    private static String sendRequest(String endpoint, String method, String body) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setMethod(method);
        req.setHeader('Content-Type', 'application/json');
        //req.setHeader('Authorization', 'Bearer ' + getAccessToken());
        
        if (body != null) {
            req.setBody(body);
        }
        
        req.setTimeout(120000);
        
        Http http = new Http();
        HttpResponse res = http.send(req);
        System.debug('Response Code: ' + res.getStatusCode());
        System.debug('Response Body: ' + res.getBody());
        
        if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
            return res.getBody();
        } else {
            throw new RevenueCloudException('HTTP Error ' + res.getStatusCode() + ': ' + res.getBody());
        }
    }

    /**
     * Helper to get Access Token
     */
    // private static String getAccessToken() {
    //     PSTAPI_Config__mdt config = PSTAPI_Config__mdt.getInstance('Default');
    //     if (config == null) {
    //         throw new RevenueCloudException('PSTAPI Configuration not found.');
    //     }
    //     return PSTAPIService.getAccessToken(config.Client_Id__c, config.Client_Secret__c);
    // }

}