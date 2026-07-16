/**
* @File Name : OptimizeQuoteCloneService.cls
* @Description :
* @Author :
* @Last Modified By : ChangeMeIn@UserSettingsUnder.SFDoc
* @Last Modified On : 03-26-2026
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | December 12, 2025 |   | Initial Version
**/

public class OptimizeQuoteCloneService {

    // Cached ProductRelationshipTypeId (queried once per transaction)
    private static Id cachedProductRelationshipTypeId;

    @AuraEnabled
    public static List<ProductSellingModel> getProductSellingModel(){
        try {
            return [Select Id,Name From ProductSellingModel Where (Name = 'Annual Fee' or Name = 'Monthly Fee')];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }


    @AuraEnabled
    public static List<Product2> getMissingProducts(
        List<Id> productIds,
        Id pricebookId,
        String currencyCode,
        Id productSellingModelId
    ) {
        Set<Id> uniqueProducts = new Set<Id>(productIds);

        // Fetch ALL PBEs for these products
        List<PricebookEntry> pbes = [
            SELECT Product2Id, ProductSellingModelId
            FROM PricebookEntry
            WHERE Product2Id IN :uniqueProducts
            AND Pricebook2Id = :pricebookId
            AND CurrencyIsoCode = :currencyCode
            AND IsActive = true
        ];

        // Group PBEs by Product (Apex way)
        Map<Id, List<PricebookEntry>> productToPbes =
        new Map<Id, List<PricebookEntry>>();

        for (PricebookEntry pbe : pbes) {
            if (!productToPbes.containsKey(pbe.Product2Id)) {
                productToPbes.put(
                    pbe.Product2Id,
                    new List<PricebookEntry>()
                );
            }
            productToPbes.get(pbe.Product2Id).add(pbe);
        }

        Set<Id> missing = new Set<Id>();

        for (Id productId : uniqueProducts) {
            List<PricebookEntry> entries = productToPbes.get(productId);

            // No PBE at all → missing
            if (entries == null || entries.isEmpty()) {
                missing.add(productId);
                continue;
            }

            // Only one PBE → always valid
            if (entries.size() == 1) {
                continue;
            }

            // Multiple PBEs → must match selected selling model
            Boolean matchFound = false;
            for (PricebookEntry pbe : entries) {
                if (pbe.ProductSellingModelId == productSellingModelId) {
                    matchFound = true;
                    break;
                }
            }

            if (!matchFound) {
                missing.add(productId);
            }
        }

        return [
            SELECT Id, Name
            FROM Product2
            WHERE Id IN :missing
        ];
    }


    /**
     * Main entry: create new Quote using PST API and rebuild bundle relationships in payload
     *
     * Inputs mirror your previous createQuoteFromQuote signature.
     *
     * Returns Map with keys: success (Boolean), quoteId (String), errors (Object)
     */
    @AuraEnabled
public static Map<String, Object> createQuoteFromQuote(
    String newQuoteName,
    String opportunityId,
    String quoteAccountId,
    String pricebookId,
    String currencyCode,
    List<Map<String, Object>> lineItems,
    String productSellingModelId,
    Map<String, Object> quoteFields,
    Id originalQuoteId                     // ← NEW PARAMETER
) {
    System.debug('==== QuoteCloneService.createQuoteFromQuote START ====');
    System.debug('Inputs: ' + JSON.serializePretty(new Map<String,Object>{
        'newQuoteName' => newQuoteName,
        'opportunityId' => opportunityId,
        'quoteAccountId' => quoteAccountId,
        'pricebookId' => pricebookId,
        'currencyCode' => currencyCode,
        'incomingLineCount' => lineItems == null ? 0 : lineItems.size(),
        'quoteFields' => quoteFields,
        'originalQuoteId' => originalQuoteId   // ← NEW
    }));

     // Defensive
        if (lineItems == null) lineItems = new List<Map<String,Object>>();

        // STEP 1: collect supplied QLI Ids (old QLI ids) if any
        Set<Id> qliIds = new Set<Id>();
        for (Map<String, Object> li : lineItems) {
            if (li.containsKey('Id') && li.get('Id') != null) {
                try {
                    qliIds.add(Id.valueOf(String.valueOf(li.get('Id'))));
                } catch (Exception ex) {
                    System.debug('⚠ Could not cast incoming Id: ' + li.get('Id') + ' | ' + ex.getMessage());
                }
            }
        }
        System.debug('Step1: qliIds => ' + qliIds);

        // OPTIMIZED STEP 2: build qliToProduct map from incoming data (avoid SOQL)
        Map<Id, Id> qliToProduct = new Map<Id, Id>();
        for (Map<String, Object> li : lineItems) {
            Id qliId = null;
            Id prodId = null;
            if (li.containsKey('Id') && li.get('Id') != null) {
                try { qliId = Id.valueOf(String.valueOf(li.get('Id'))); } catch (Exception e) { /* ignore */ }
            }
            if (li.containsKey('Product2Id') && li.get('Product2Id') != null) {
                try { prodId = Id.valueOf(String.valueOf(li.get('Product2Id'))); } catch (Exception e) { /* ignore */ }
            }
            if (qliId != null && prodId != null) {
                qliToProduct.put(qliId, prodId);
            }
        }
        System.debug('Step2: qliToProduct => ' + JSON.serialize(qliToProduct));

        // STEP 3: load existing QuoteLineRelationship for provided child QLIs
        Map<Id, Id> childToParentQLI = new Map<Id, Id>();
        if (!qliIds.isEmpty()) {
            for (QuoteLineRelationship rel : [
                SELECT MainQuoteLineId, AssociatedQuoteLineId
                FROM QuoteLineRelationship
                WHERE AssociatedQuoteLineId IN :qliIds
            ]) {
                childToParentQLI.put(rel.AssociatedQuoteLineId, rel.MainQuoteLineId);
            }
        }
        
        System.debug('Step3: childToParentQLI => ' + JSON.serialize(childToParentQLI));

        // STEP 4: collect NON-default child lists per parent (to re-create relationships)
        Map<Id, List<Id>> parentToNonDefaultChildQLI = new Map<Id, List<Id>>();
        Map<Id, Set<Id>> parentProductToNonDefaultChildProducts = new Map<Id, Set<Id>>();

        // These collections will be used to build PST payload: line item maps + relationship descriptors
        List<Map<String,Object>> pstLineItems = new List<Map<String,Object>>();

        // Also will store a helper map oldChildQLI -> chosen Product2Id (Id) for later relationship mapping
        Map<Id, Id> oldQLIToProduct = new Map<Id, Id>();

        /*───────────────────────────────────────────────────────────
           OPTIMIZATION: Preload ALL ProductRelatedComponent BEFORE the loop
           - Collect potential parent/child products via pre-iteration
           - Query once in bulk
           - Build maps for isDefault check AND PRC Ids
        ───────────────────────────────────────────────────────────*/
        Set<Id> potentialParentProducts = new Set<Id>();
        Set<Id> potentialChildProducts = new Set<Id>();

        // Pre-iterate to collect sets (without deciding default yet)
        for (Map<String, Object> incoming : lineItems) {
            Id incomingQLIId = null;
            if (incoming.containsKey('Id') && incoming.get('Id') != null) {
                try { incomingQLIId = Id.valueOf(String.valueOf(incoming.get('Id'))); } 
                catch (Exception e) { /* ignore */ }
            }

            Id prod2Id = null;
            if (incoming.containsKey('Product2Id') && incoming.get('Product2Id') != null) {
                try { prod2Id = Id.valueOf(String.valueOf(incoming.get('Product2Id'))); } catch (Exception e) { /* ignore */ }
            }

            if (incomingQLIId != null && childToParentQLI.containsKey(incomingQLIId) && prod2Id != null) {
                Id oldParentQLI = childToParentQLI.get(incomingQLIId);
                Id oldParentProduct = qliToProduct.get(oldParentQLI);
                if (oldParentProduct != null) {
                    potentialParentProducts.add(oldParentProduct);
                    potentialChildProducts.add(prod2Id);
                }
            }
        }

        // Bulk query PRC
        Map<String, Boolean> parentChildToIsDefault = new Map<String, Boolean>();
        Map<String, Id> parentChildToPRC = new Map<String, Id>();

        if (!potentialParentProducts.isEmpty() && !potentialChildProducts.isEmpty()) {
            for (ProductRelatedComponent prc : [
                SELECT Id, ParentProductId, ChildProductId, IsDefaultComponent
                FROM ProductRelatedComponent
                WHERE ParentProductId IN :potentialParentProducts
                  AND ChildProductId IN :potentialChildProducts
            ]) {
                String key = String.valueOf(prc.ParentProductId) + '_' + String.valueOf(prc.ChildProductId);
                parentChildToIsDefault.put(key, prc.IsDefaultComponent);
                parentChildToPRC.put(key, prc.Id);
            }
        }

        System.debug('Preloaded isDefault map: ' + JSON.serialize(parentChildToIsDefault));
        System.debug('Preloaded PRC map: ' + JSON.serialize(parentChildToPRC));


        // System.debug('Bulk PBEs: ' + JSON.serialize(productToPBE));
        Set<Id> uniqueProducts = new Set<Id>();
        for (Map<String, Object> li : lineItems) {
            if (li.containsKey('Product2Id') && li.get('Product2Id') != null) {
                try {
                    uniqueProducts.add(Id.valueOf(String.valueOf(li.get('Product2Id'))));
                } catch (Exception e) {}
            }
        }

        String effectivePBId = pricebookId;
        if (String.isBlank(effectivePBId) && !String.isBlank(quoteAccountId)) {
            effectivePBId = QuoteInfoService.getPricebookFromAccount(quoteAccountId);
        }

        if (String.isBlank(effectivePBId)) {
            throw new AuraHandledException(
                'The Billing Account does not have a Pricebook assigned. ' +
                'Please assign a Pricebook on the Account before cloning the Quote.'
            );
        }

        /*───────────────────────────────────────────────────────────
           PRICEBOOK COMPARISON: Determine if original pricebook matches
           - Same pricebook  → preserve original UnitPrice, Qty, Discount
           - Different pricebook → let PST use new pricebook's catalog prices
        ───────────────────────────────────────────────────────────*/
        Boolean samePricebook = false;
        if (originalQuoteId != null) {
            List<Quote> origQuotes = [SELECT Pricebook2Id FROM Quote WHERE Id = :originalQuoteId LIMIT 1];
            if (!origQuotes.isEmpty() && String.valueOf(origQuotes[0].Pricebook2Id) == effectivePBId) {
                samePricebook = true;
            }
        }
        System.debug('Pricebook match check: samePricebook = ' + samePricebook + ' | effectivePBId = ' + effectivePBId);

        // Load ALL PBEs (no selling model filter)
        Map<Id, List<PricebookEntry>> productToPbes =
            new Map<Id, List<PricebookEntry>>();

        if (!uniqueProducts.isEmpty() && !String.isBlank(effectivePBId)) {

            for (PricebookEntry pbe : [
                SELECT Id,
                    Product2Id,
                    ProductSellingModelId,
                    ProductSellingModel.SellingModelType
                FROM PricebookEntry
                WHERE Product2Id IN :uniqueProducts
                AND Pricebook2Id = :effectivePBId
                AND CurrencyIsoCode = :currencyCode
                AND IsActive = true
            ]) {
                if (!productToPbes.containsKey(pbe.Product2Id)) {
                    productToPbes.put(pbe.Product2Id, new List<PricebookEntry>());
                }
                productToPbes.get(pbe.Product2Id).add(pbe);
            }
        }

        System.debug('Loaded PBEs by product');
        System.debug(JSON.serialize(productToPbes));

        //System.debug('Bulk Selling Models: ' + JSON.serialize(productToSellingModel));

        // STEP 5: iterate incoming lines and build PST line maps (skipping default bundle children)
        for (Map<String, Object> incoming : lineItems) {

            // defensive casting
            Id incomingQLIId = null;
            if (incoming.containsKey('Id') && incoming.get('Id') != null) {
                try { incomingQLIId = Id.valueOf(String.valueOf(incoming.get('Id'))); } 
                catch (Exception e) { System.debug('⚠ incoming id cast failed: ' + e.getMessage()); }
            }

            Id prod2Id = null;
            String prod2Raw = null;
            if (incoming.containsKey('Product2Id') && incoming.get('Product2Id') != null) {
                prod2Raw = String.valueOf(incoming.get('Product2Id'));
                try { prod2Id = Id.valueOf(prod2Raw); } catch (Exception e) { /* ignore */ }
            }

            System.debug('Processing incoming row: qli=' + incomingQLIId + ' prod=' + prod2Raw);

            Boolean skip = false;

            // If this incoming QLI is a child according to QuoteLineRelationship, determine defaultness
            if (incomingQLIId != null && childToParentQLI.containsKey(incomingQLIId)) {
                Id oldParentQLI = childToParentQLI.get(incomingQLIId);
                Id oldParentProduct = qliToProduct.get(oldParentQLI);

                System.debug('  is child -> oldParentQLI=' + oldParentQLI + ' oldParentProduct=' + oldParentProduct);

                Boolean isDefault = false;
                if (oldParentProduct != null && prod2Raw != null) {
                    String key = String.valueOf(oldParentProduct) + '_' + prod2Raw;
                    isDefault = parentChildToIsDefault.containsKey(key) ? parentChildToIsDefault.get(key) : false;
                } else {
                    System.debug('  cannot determine defaultness (missing parentProduct or childProduct)');
                }

                if (isDefault) {
                    System.debug('  skipping default child product ' + prod2Raw);
                    skip = true;
                } else {
                    // keep, and add to maps for relationship recreation
                    if (!parentToNonDefaultChildQLI.containsKey(oldParentQLI)) parentToNonDefaultChildQLI.put(oldParentQLI, new List<Id>());
                    parentToNonDefaultChildQLI.get(oldParentQLI).add(incomingQLIId);

                    if (oldParentProduct != null && prod2Id != null) {
                        if (!parentProductToNonDefaultChildProducts.containsKey(oldParentProduct)) parentProductToNonDefaultChildProducts.put(oldParentProduct, new Set<Id>());
                        parentProductToNonDefaultChildProducts.get(oldParentProduct).add(prod2Id);
                    }

                    if (incomingQLIId != null && prod2Id != null) {
                        oldQLIToProduct.put(incomingQLIId, prod2Id);
                    }
                }
            } // end if child

            if (skip) continue;

            // Build PST line item map — dynamic: copy any keys present on incoming plus resolved PricebookEntry & subscription term patch
            Map<String,Object> liForPST = new Map<String,Object>();


            Id resolvedPbe;
            String sellingModel;

            List<PricebookEntry> pbes = prod2Id != null
                ? productToPbes.get(prod2Id)
                : null;

            if (pbes == null || pbes.isEmpty()) {
                throw new AuraHandledException(
                    'No active PricebookEntry found for product ' + prod2Raw
                );
            }

            // Only one PBE → always use it
            if (pbes.size() == 1) {
                resolvedPbe = pbes[0].Id;
                sellingModel = pbes[0].ProductSellingModel.SellingModelType;
            } 
            // Multiple PBEs → must match selected selling model
            else {
                for (PricebookEntry pbe : pbes) {
                    if (pbe.ProductSellingModelId == productSellingModelId) {
                        resolvedPbe = pbe.Id;
                        sellingModel = pbe.ProductSellingModel.SellingModelType;
                        break;
                    }
                }

                if (resolvedPbe == null) {
                    throw new AuraHandledException(
                        'Selected selling model not available for product ' + prod2Raw
                    );
                }
            }

            liForPST.put('PricebookEntryId', resolvedPbe);

            // Always include Product2Id for PST graph
            liForPST.put('Product2Id', prod2Id);

            // Copy standard fields — conditionally include pricing fields based on pricebook match
            List<String> knownFields;
            if (samePricebook) {
                // Same pricebook: copy ALL fields including price/qty/discount
                knownFields = new List<String>{
                    'Quantity', 'UnitPrice', 'StartDate', 'EndDate', 'Discount',
                    'BillingFrequency', 'ItemSubscriptionTerm', 'PeriodBoundary'
                };
            } else {
                // Different pricebook: exclude UnitPrice
                // Let PST use the new pricebook's catalog prices, but retain Quantity and Discount
                knownFields = new List<String>{
                    'Quantity', 'Discount', 'StartDate', 'EndDate',
                    'BillingFrequency', 'ItemSubscriptionTerm', 'PeriodBoundary'
                };
            }

            for (String f : knownFields) {
                if (incoming.containsKey(f)) {
                    liForPST.put(f, incoming.get(f));
                }
            }

            // Copy any additional custom fields dynamically
            Set<String> excludedKeys = new Set<String>{'Id'};
            if (!samePricebook) {
                excludedKeys.add('UnitPrice');
            }

            for (String key : incoming.keySet()) {
                if (!liForPST.containsKey(key) && !excludedKeys.contains(key)) {
                    liForPST.put(key, incoming.get(key));
                }
            }

            // -----------------------------
            // APPLY SUBSCRIPTION TERM PATCH
            // -----------------------------
            // incomingTerm (may be null or 0)
            Integer incomingTerm = null;
            if (incoming.containsKey('SubscriptionTerm') && incoming.get('SubscriptionTerm') != null) {
                try { incomingTerm = Integer.valueOf(String.valueOf(incoming.get('SubscriptionTerm'))); } catch (Exception ex) { incomingTerm = null; }
            }

            Date incomingStartDate = null;
            if (incoming.containsKey('StartDate') && incoming.get('StartDate') != null) {
                try {
                    incomingStartDate = Date.valueOf(String.valueOf(incoming.get('StartDate')));
                } catch (Exception ex) {
                    incomingStartDate = null;
                }
            }

            // fetch selling model from bulk map
            // String sellingModel = prod2Id != null ? productToSellingModel.get(prod2Id) : null;
            // System.debug(' sellingModel for product ' + prod2Id + ' => ' + sellingModel);

            // decide finalSubscriptionTerm (null => omitted in PST or explicit null; we choose explicit null to match your request)
            Integer finalSubscriptionTerm = incomingTerm;
            Date finalStartDate = incomingStartDate;
            if (sellingModel == 'OneTime') {
                finalSubscriptionTerm = null; // **this is the requested change: null, not 0**
                finalStartDate = null;
            } else if (sellingModel == 'TermDefined' || sellingModel == 'Evergreen') {
                if (incomingTerm == null || incomingTerm == 0) {
                    finalSubscriptionTerm = 1;
                }
                if (incomingStartDate == null) {
                    finalStartDate = Date.today();
                }
            }
            // Set the subscription term into map (if finalSubscriptionTerm is null -> include with null explicitly)
            if (finalSubscriptionTerm == null) {
                // include key with null (JSON will show null) — PST builder will serialize that
                liForPST.put('SubscriptionTerm', null);
                liForPST.put('StartDate', null);
                liForPST.put('EndDate', null);
            } else {
                liForPST.put('SubscriptionTerm', finalSubscriptionTerm);
                liForPST.put('PeriodBoundary', 'Anniversary'); // Changed for PeriodBoundary
                liForPST.put('StartDate', finalStartDate);
            }

            // -----------------------------
            // CLEAR DATES FOR ONE-TIME PRODUCTS
            // -----------------------------
            // One-Time products should not have subscription-related fields populated
            // as per Revenue Cloud requirements
            // if (sellingModel == 'OneTime') {
            //     liForPST.put('StartDate', null);
            //     liForPST.put('EndDate', null);
            // }

            // Add to pst line items
            pstLineItems.add(liForPST);
        } // end for incoming lines

        System.debug('PST LINE ITEMS built: ' + JSON.serializePretty(pstLineItems));
        System.debug('parentToNonDefaultChildQLI: ' + JSON.serialize(parentToNonDefaultChildQLI));

        /*───────────────────────────────────────────────────────────
           STEP 6 — BUILD RELATION DESCRIPTORS FOR PST PAYLOAD
           (Uses preloaded parentChildToPRC map)
        ───────────────────────────────────────────────────────────*/
        List<Map<String,Object>> relationshipDescriptors = new List<Map<String,Object>>();

        // Build product -> index mapping for PST line references
        Map<String, List<Integer>> prodToIndices = new Map<String, List<Integer>>();
        for (Integer i = 0; i < pstLineItems.size(); i++) {
            String prod = (String)pstLineItems[i].get('Product2Id');
            if (prod != null) {
                if (!prodToIndices.containsKey(prod)) prodToIndices.put(prod, new List<Integer>());
                prodToIndices.get(prod).add(i+1);
            }
        }

        // Build relationships
        for (Id oldParentQLI : parentToNonDefaultChildQLI.keySet()) {

            Id parentProd = qliToProduct.get(oldParentQLI);
            String parentProdStr = String.valueOf(parentProd);

            List<Id> oldChildren = parentToNonDefaultChildQLI.get(oldParentQLI);
            oldChildren.sort();

            if (!prodToIndices.containsKey(parentProdStr)) continue;

            Integer newParentIdx = prodToIndices.get(parentProdStr)[0];

            for (Id oldChildQLI : oldChildren) {

                Id childProd = qliToProduct.get(oldChildQLI);
                String childProdStr = String.valueOf(childProd);

                if (!prodToIndices.containsKey(childProdStr)) continue;

                Integer newChildIdx = prodToIndices.get(childProdStr)[0];

                // Find PRC (using preloaded map)
                Id prcId = parentChildToPRC.get(parentProdStr + '_' + childProdStr);

                Map<String,Object> rel = new Map<String,Object>{
                    'ProductRelationshipTypeId' => getProductRelationshipTypeId(),
                    'ProductRelatedComponentId' => prcId,
                    'MainQuoteLineId' => '@{refQuoteLineItem' + newParentIdx + '.id}',
                    'AssociatedQuoteLineId' => '@{refQuoteLineItem' + newChildIdx + '.id}',
                    'AssociatedQuoteLinePricing' => 'NotIncludedInBundlePrice'
                };

                relationshipDescriptors.add(rel);
            }
        }

        /*───────────────────────────────────────────────────────────
           STEP 7 — Build PST Payload
        ───────────────────────────────────────────────────────────*/
        Map<String,Object> pstPayload = PSTAPIService.buildPayloadForQuote(
            newQuoteName,
            opportunityId,
            quoteAccountId,
            null, // no PricebookId — Quote flow sets it
            pstLineItems,
            relationshipDescriptors,
            quoteFields  // NEW: Pass to builder
        );

        /*───────────────────────────────────────────────────────────
           STEP 7.5 — Capture original pricing data (for same-pricebook restoration)
        ───────────────────────────────────────────────────────────*/
        Map<Id, Map<String, Object>> originalPricingByQLI = new Map<Id, Map<String, Object>>();
        if (samePricebook) {
            for (Map<String, Object> li : lineItems) {
                Id qliId = null;
                if (li.get('Id') != null) {
                    try { qliId = Id.valueOf(String.valueOf(li.get('Id'))); } catch (Exception e) { /* ignore */ }
                }
                if (qliId != null) {
                    originalPricingByQLI.put(qliId, new Map<String, Object>{
                        'Product2Id'  => li.get('Product2Id'),
                        'UnitPrice'   => li.get('UnitPrice'),
                        'Discount'    => li.get('Discount'),
                        'Quantity'    => li.get('Quantity')
                    });
                }
            }
            System.debug('Captured original pricing for ' + originalPricingByQLI.size() + ' QLIs');
        }

        /*───────────────────────────────────────────────────────────
           STEP 8 — Capture OLD subscription term info (before PST)
        ───────────────────────────────────────────────────────────*/
        // Changed to List-based storage to handle duplicate fingerprints
        Map<String, List<Map<String, Object>>> oldDefaultChildFingerprintData = new Map<String, List<Map<String, Object>>>();

        for (Map<String, Object> li : lineItems) {

            Id childQLIId = (Id) li.get('Id');
            if (childQLIId == null) continue;

            Integer term = li.get('SubscriptionTerm') != null
                ? Integer.valueOf(String.valueOf(li.get('SubscriptionTerm')))
                : null;
            // Removed: if (term == null) continue; - We still need to capture Product_Name__c and Product_Description__c

            Id parentQLIId = childToParentQLI.get(childQLIId);
            if (parentQLIId == null) continue;

            Id parentProductId = qliToProduct.get(parentQLIId);
            Id childProductId = (Id) li.get('Product2Id');
            if (parentProductId == null || childProductId == null) continue;

            Integer parentQty = 1;
            Integer childQty = 1;
            Decimal discount = 0.00;

            for (Map<String, Object> pli : lineItems) {
                if (pli.get('Id') == parentQLIId) {
                    parentQty = pli.get('Quantity') != null
                        ? Integer.valueOf(String.valueOf(pli.get('Quantity')))
                        : 1;
                    break;
                }
            }

            childQty = li.get('Quantity') != null
                ? Integer.valueOf(String.valueOf(li.get('Quantity')))
                : 1;

            discount = li.get('Discount') != null
                ? Decimal.valueOf(String.valueOf(li.get('Discount'))).setScale(2)
                : 0.00;

            String defaultKey = parentProductId + '_' + childProductId;
            if (!parentChildToIsDefault.containsKey(defaultKey) ||
                !parentChildToIsDefault.get(defaultKey)) {
                continue;
            }

            String fingerprint =
                parentProductId + '|' +
                childProductId + '|' +
                parentQty + '|' +
                childQty + '|' +
                discount + '|' + 
                term;

            // Use List-based storage to handle duplicate fingerprints
            if (!oldDefaultChildFingerprintData.containsKey(fingerprint)) {
                oldDefaultChildFingerprintData.put(fingerprint, new List<Map<String, Object>>());
            }
            oldDefaultChildFingerprintData.get(fingerprint).add(
                new Map<String, Object>{
                    'SubscriptionTerm' => term,
                    'Product_Name__c' => li.get('Product_Name__c'),
                    'Product_Description__c' => li.get('Product_Description__c')
                }
            );
        }

        System.debug('Captured OLD fingerprints => ' +
            JSON.serialize(oldDefaultChildFingerprintData));

        /*───────────────────────────────────────────────────────────
           STEP 9 — Call PST API
        ───────────────────────────────────────────────────────────*/
    PSTAPIService.QuotePlacementResponse resp;
    try {
        resp = PSTAPIService.placeQuote(pstPayload);
            System.debug('resp==>'+resp);
    } catch (Exception ex) {
        return new Map<String,Object>{
            'success' => false,
            'quoteId' => null,
            'errors' => ex.getMessage()
        };
    }

        /*───────────────────────────────────────────────────────────
           STEP 10 — Post-PST Async Processing
           - Same pricebook: PostPSTPriceRestorer → PostPSTDefaultChildFixer → CalloutPricingProcedure
           - Different pricebook: PostPSTDefaultChildFixer → CalloutPricingProcedure (current behavior)
        ───────────────────────────────────────────────────────────*/ 
    if (!Test.isRunningTest()) {
        if (samePricebook) {
            // Chain: restore prices first, then fix default children, then reprice
            System.enqueueJob(new PostPSTPriceRestorer(
                resp.salesTransactionId,
                originalPricingByQLI,
                oldDefaultChildFingerprintData
            ));
        } else {
            // Different pricebook: skip price restoration, go straight to default child fixer
            System.enqueueJob(new PostPSTDefaultChildFixer(
                resp.salesTransactionId,
                oldDefaultChildFingerprintData
            ));
        }
    }

    // ===================================================================
    // 🔥 NEW: Clone Customization Line Items (EXACTLY same as cloneQuoteWithIPQ)
    // ===================================================================
    if (resp != null && resp.isSuccess && originalQuoteId != null) {
        List<Customization_Line_Item__c> originalItems = [
            SELECT Id, Description__c, Development_Efforts__c, Documentation_Efforts__c, Name,
                   Other_Efforts__c, Proposal__c, QA_Efforts__c, Rates__c, Remarks__c,
                   Timeline__c, Additional_License__c, Onsite_Visit__c, Remote_Config__c, Notes__c,
                   Line_Item_No__c, Tech_Sales_Remarks__c, Engineering_Remarks__c
            FROM Customization_Line_Item__c 
            WHERE Quote__c = :originalQuoteId
        ];

        List<Customization_Line_Item__c> newItems = new List<Customization_Line_Item__c>();
        for (Customization_Line_Item__c item : originalItems) {
            Customization_Line_Item__c newItem = item.clone(false, true, false, false);
            newItem.Quote__c = resp.salesTransactionId;   // new Quote Id from PST
            newItems.add(newItem);
        }

        if (!newItems.isEmpty()) {
            insert newItems;
            System.debug('✅ Cloned ' + newItems.size() + ' Customization Line Items to new Quote ' + resp.salesTransactionId);
            IPQDynamicFieldController.mapQuoteLineCustomizations(resp.salesTransactionId);
        }
    }
    // ===================================================================

    return new Map<String,Object>{
        'success' => resp != null && resp.isSuccess,
        'quoteId' => resp != null ? resp.salesTransactionId : '',
        'errors' => resp != null ? resp.responseError : null
    };
}

    /**
     * Get ProductRelationshipTypeId (cached per transaction)
     * Queries the ProductRelationshipType by name dynamically
     */
    private static Id getProductRelationshipTypeId() {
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

    @AuraEnabled
public static List<Map<String, Object>> getCloneableQuoteLineItems(Id originalQuoteId) {
    if (originalQuoteId == null) return new List<Map<String, Object>>();

    // All fields the PST logic actually uses + the two custom fields the PostPSTDefaultChildFixer needs
    List<QuoteLineItem> qlis = [
        SELECT 
            Id, Product2Id, Quantity, UnitPrice, Discount,
            StartDate, EndDate, SubscriptionTerm, 
            BillingFrequency, PeriodBoundary,
            Product_Name__c, Product_Description__c,
            Description, ServiceDate, PricebookEntryId,
            Customization_Line_No__c
        FROM QuoteLineItem 
        WHERE QuoteId = :originalQuoteId 
        ORDER BY SortOrder ASC
    ];

    List<Map<String, Object>> result = new List<Map<String, Object>>();
    for (QuoteLineItem qli : qlis) {
        Map<String, Object> m = new Map<String, Object>{
            'Id'                  => qli.Id,                    // old QLI Id → used for bundle mapping
            'Product2Id'          => qli.Product2Id,
            'Quantity'            => qli.Quantity,
            'UnitPrice'           => qli.UnitPrice,
            'Discount'            => qli.Discount,
            'StartDate'           => qli.StartDate,
            'EndDate'             => qli.EndDate,
            'SubscriptionTerm'    => qli.SubscriptionTerm,
            'BillingFrequency'    => qli.BillingFrequency,
            'PeriodBoundary'      => qli.PeriodBoundary,
            'Product_Name__c'     => qli.Product_Name__c,
            'Product_Description__c' => qli.Product_Description__c,
            'Customization_Line_No__c' => qli.Customization_Line_No__c
        };
        result.add(m);
    }
    return result;
}
} // end class