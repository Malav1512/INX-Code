/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-10-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class QuoteLineItemHelper {
    public static Boolean isSystemUpdate = false;
    public static void updateQuoteTotals(Set<Id> quoteIds) {
        List<Quote> quotesToUpdate = new List<Quote>();
        Map<Id, List<QuoteLineItem>> quoteLineItemsMap = new Map<Id, List<QuoteLineItem>>();

        for (QuoteLineItem qli : [
            SELECT QuoteId, Discount__c, Margin__c 
            FROM QuoteLineItem 
            WHERE QuoteId IN :quoteIds
        ]) {
            if (!quoteLineItemsMap.containsKey(qli.QuoteId)) {
                quoteLineItemsMap.put(qli.QuoteId, new List<QuoteLineItem>());
            }
            quoteLineItemsMap.get(qli.QuoteId).add(qli);
        }

        for (Id quoteId : quoteLineItemsMap.keySet()) {
            Decimal totalDiscount = 0;
            Decimal totalMargin = 0;

            for (QuoteLineItem qli : quoteLineItemsMap.get(quoteId)) {
                totalDiscount += (qli.Discount__c != null ? qli.Discount__c : 0);
                totalMargin   += (qli.Margin__c != null ? qli.Margin__c : 0);
            }

            totalDiscount = totalDiscount.setScale(2, RoundingMode.HALF_UP);
            totalMargin   = totalMargin.setScale(2, RoundingMode.HALF_UP);

            quotesToUpdate.add(new Quote(
                Id = quoteId,
                Total_Discounts__c = totalDiscount,
                Quote_Margin__c = totalMargin
            ));
        }

        if (!quotesToUpdate.isEmpty()) {
            update quotesToUpdate;
        }
    }

    public static void updateQuoteTotalsRLM(Set<Id> quoteIds) {
        List<Quote> quotesToUpdate = new List<Quote>();
        Map<Id, Quote> quoteMap = new Map<Id, Quote>(
            [SELECT Id, LumpsumDiscount__c
             FROM Quote
             WHERE Id IN :quoteIds]
        );
        Map<Id, List<QuoteLineItem>> quoteLineItemsMap = new Map<Id, List<QuoteLineItem>>();

        //  Fetch QLIs with required fields + PricebookEntry
        for (QuoteLineItem qli : [
            SELECT QuoteId,
                Discount__c,
                Margin__c,
                UnitPrice,
                NetUnitPrice,
                PricebookEntry.UnitPrice
            FROM QuoteLineItem
            WHERE QuoteId IN :quoteIds
        ]) {

            if (!quoteLineItemsMap.containsKey(qli.QuoteId)) {
                quoteLineItemsMap.put(qli.QuoteId, new List<QuoteLineItem>());
            }
            quoteLineItemsMap.get(qli.QuoteId).add(qli);
        }

        //  Process each Quote
        for (Id quoteId : quoteLineItemsMap.keySet()) {

            Decimal totalDiscount = 0;
            Decimal totalMargin   = 0;

            for (QuoteLineItem qli : quoteLineItemsMap.get(quoteId)) {

                Decimal listPrice = (qli.PricebookEntry.UnitPrice != null)
                                    ? qli.PricebookEntry.UnitPrice : 0;
                Decimal salesPrice = (qli.UnitPrice != null ? qli.UnitPrice : 0);
                Decimal netPrice   = (qli.NetUnitPrice != null ? qli.NetUnitPrice : 0);
                Decimal diff = salesPrice - netPrice;

                totalDiscount += (qli.Discount__c != null ? qli.Discount__c : 0);
                //  Skip if List Price = 0
                if (listPrice == 0) {           
                    if (diff > 0) {
                        totalMargin += (-diff);
                    }           
                    continue; // Skip normal margin logic
                }

                //  Add Discount normally
                
                //totalDiscount += (qli.Discount__c != null ? qli.Discount__c : 0);
                //  Add existing margin
                totalMargin += (qli.Margin__c != null ? qli.Margin__c : 0);

                // //  Additional Logic:
                // // If (Sales Price - Net Unit Price) > 0
                // Decimal salesPrice = (qli.UnitPrice != null ? qli.UnitPrice : 0);
                // Decimal netPrice   = (qli.NetUnitPrice != null ? qli.NetUnitPrice : 0);

                // Decimal diff = salesPrice - netPrice;

                // if (diff > 0 && listPrice == 0) {
                //     totalMargin += (-diff);  // Add as negative value
                // }
            }

            //  ADD LUMPSUM DISCOUNT (Currency Field on Quote)
            Decimal lumpSum = (quoteMap.containsKey(quoteId) && 
                    quoteMap.get(quoteId).LumpsumDiscount__c != null)
                    ? quoteMap.get(quoteId).LumpsumDiscount__c
                    : 0;        

            totalDiscount += lumpSum;

            totalDiscount = totalDiscount.setScale(2, RoundingMode.HALF_UP);
            totalMargin   = totalMargin.setScale(2, RoundingMode.HALF_UP);

            quotesToUpdate.add(new Quote(
                Id = quoteId,
                Total_Discounts__c = totalDiscount,
                Quote_Margin__c    = totalMargin
            ));
        }

        if (!quotesToUpdate.isEmpty()) {
            update quotesToUpdate;
        }
    }
    

    public static void validateListPrice(List<QuoteLineItem> qlis) {

        // Query ASC Product ONCE
        Id allowedProductId;
        List<Product2> ascProducts = [
            SELECT Id
            FROM Product2
            WHERE Name = 'ASC'
            LIMIT 1
        ];
    
        if (!ascProducts.isEmpty()) {
            allowedProductId = ascProducts[0].Id;
        }
    
        // Safety check
        if (allowedProductId == null) {
            return;
        }
    
        for (QuoteLineItem qli : qlis) {
            if (
                qli.List_Price__c != null &&
                qli.Product2Id != allowedProductId
            ) {
                qli.List_Price__c.addError(
                    'List Price is allowed only for the specified product.'
                );
            }
        }
    }
    

    /**
     * Updates Aggregated_Total_Price__c for QuoteLineItems based on parent-child relationships
     * - Parent items: Parent's NetTotalPrice + Sum of all children's NetTotalPrice
     * - Child items: Set to 0
     * 
     * Example: If Parent A has NetTotalPrice = 50 with children (10, 10, 30), 
     *          then Aggregated_Total_Price__c = 50 + 10 + 10 + 30 = 100
     */
    public static void updateAggregatedTotalPrice(Set<Id> quoteLineItemIds) {
        if (quoteLineItemIds == null || quoteLineItemIds.isEmpty()) {
            return;
        }

        Set<Id> allAffectedIds = new Set<Id>();
        Id quoteId = null;
        
        Map<Id, QuoteLineItem> affectedQLIs = new Map<Id, QuoteLineItem>([
            SELECT Id, QuoteId, ParentQuoteLineItemId, NetTotalPrice
            FROM QuoteLineItem
            WHERE Id IN :quoteLineItemIds
        ]);

        for (QuoteLineItem qli : affectedQLIs.values()) {
            allAffectedIds.add(qli.Id);
            if (qli.QuoteId != null && quoteId == null) {
                quoteId = qli.QuoteId;
            }
            if (qli.ParentQuoteLineItemId != null) {
                allAffectedIds.add(qli.ParentQuoteLineItemId);
            }
        }

        if (quoteId == null) {
            return;
        }

        if (!allAffectedIds.isEmpty()) {
            for (QuoteLineItem childQLI : [
                SELECT Id, QuoteId, ParentQuoteLineItemId
                FROM QuoteLineItem
                WHERE ParentQuoteLineItemId IN :allAffectedIds
                AND QuoteId = :quoteId
            ]) {
                allAffectedIds.add(childQLI.Id);
                if (childQLI.ParentQuoteLineItemId != null) {
                    allAffectedIds.add(childQLI.ParentQuoteLineItemId);
                }
            }
        }

        Map<Id, QuoteLineItem> allQLIsMap = new Map<Id, QuoteLineItem>([
            SELECT Id, QuoteId, ParentQuoteLineItemId, NetTotalPrice, Aggregated_Total_Price__c
            FROM QuoteLineItem
            WHERE Id IN :allAffectedIds
        ]);

        Set<Id> parentIds = new Set<Id>();
        Map<Id, List<QuoteLineItem>> parentToChildrenMap = new Map<Id, List<QuoteLineItem>>();

        for (QuoteLineItem qli : allQLIsMap.values()) {
            if (qli.ParentQuoteLineItemId == null) {
                parentIds.add(qli.Id);
                if (!parentToChildrenMap.containsKey(qli.Id)) {
                    parentToChildrenMap.put(qli.Id, new List<QuoteLineItem>());
                }
            }
        }

        if (!parentIds.isEmpty() && quoteId != null) {
            for (QuoteLineItem childQLI : [
                SELECT Id, QuoteId, ParentQuoteLineItemId, NetTotalPrice
                FROM QuoteLineItem
                WHERE ParentQuoteLineItemId IN :parentIds
                AND QuoteId = :quoteId
            ]) {
                if (!parentToChildrenMap.containsKey(childQLI.ParentQuoteLineItemId)) {
                    parentToChildrenMap.put(childQLI.ParentQuoteLineItemId, new List<QuoteLineItem>());
                }
                parentToChildrenMap.get(childQLI.ParentQuoteLineItemId).add(childQLI);
            }
        }

        List<QuoteLineItem> qlisToUpdate = new List<QuoteLineItem>();

        for (Id parentId : parentIds) {
            QuoteLineItem parentQLI = allQLIsMap.get(parentId);
            
            Decimal aggregatedTotal = (parentQLI != null && parentQLI.NetTotalPrice != null) 
                                        ? parentQLI.NetTotalPrice 
                                        : 0;
            
            if (parentToChildrenMap.containsKey(parentId)) {
                for (QuoteLineItem child : parentToChildrenMap.get(parentId)) {
                    aggregatedTotal += (child.NetTotalPrice != null ? child.NetTotalPrice : 0);
                }
            }

            if (parentQLI != null && parentQLI.Aggregated_Total_Price__c != aggregatedTotal) {
                qlisToUpdate.add(new QuoteLineItem(
                    Id = parentId,
                    Aggregated_Total_Price__c = aggregatedTotal
                ));
            }
        }

        for (QuoteLineItem qli : allQLIsMap.values()) {
            if (qli.ParentQuoteLineItemId != null && qli.Aggregated_Total_Price__c != 0) {
                qlisToUpdate.add(new QuoteLineItem(
                    Id = qli.Id,
                    Aggregated_Total_Price__c = 0
                ));
            }
        }

        if (!qlisToUpdate.isEmpty()) {
            TriggerBypassUtil.bypassQLITrigger = true;
            update qlisToUpdate;
            TriggerBypassUtil.bypassQLITrigger = false;
            //System.enqueueJob(new CalloutPricingProcedure(quoteId));
        }
    }
	
	/* For Copy List_Price__c to SalesPrice*/
    
    public static void updateUnitPriceFromListPrice(Set<Id> qliIds) {

        Id TARGET_PRODUCT_ID ;

        // Query ASC Product ONCE
        List<Product2> ascProducts = [
            SELECT Id
            FROM Product2
            WHERE Name = 'ASC'
            LIMIT 1
        ];
    
        if (!ascProducts.isEmpty()) {
           TARGET_PRODUCT_ID = ascProducts[0].Id;
        }
        List<QuoteLineItem> qlisToUpdate = new List<QuoteLineItem>();
        List<Id> quoteIds = new List<Id>();

        for (QuoteLineItem qli : [
            SELECT Id, List_Price__c, UnitPrice, Product2Id,quoteId
            FROM QuoteLineItem
            WHERE Id IN :qliIds
        ]) {
            if (
                qli.Product2Id == TARGET_PRODUCT_ID &&
                qli.List_Price__c != null &&
                qli.UnitPrice != qli.List_Price__c
            ) {
                qli.UnitPrice = qli.List_Price__c;
                qlisToUpdate.add(qli);
                quoteIds.add(qli.QuoteId);
            }
        }
        System.debug('qlisToUpdate : ' +qlisToUpdate);
        System.debug('QuoteIds for pricing: ' + quoteIds);

        if (!qlisToUpdate.isEmpty()) {
            TriggerBypassUtil.bypassQLITrigger = true;
            update qlisToUpdate;
            TriggerBypassUtil.bypassQLITrigger = false;

			
        }
        
        if(!quoteIds.isEmpty()){
            System.debug('QuoteIds for pricing: ' + quoteIds[0]);
            //System.enqueueJob(new CalloutPricingProcedure(quoteIds[0]));
        }
    }

     @future
    public static void updateCustomizationCostFuture(List<Id> quoteIds) {

        System.debug('=== FUTURE START ===');
        System.debug('QuoteIds: ' + quoteIds);

        if (quoteIds == null || quoteIds.isEmpty()) {
            System.debug('No QuoteIds received. Exiting.');
            return;
        }

        // 🔹 Aggregate SUM (NOW WILL READ COMMITTED DATA ✅)
        List<AggregateResult> results = [
            SELECT QuoteId, SUM(TotalPrice) totalCost
            FROM QuoteLineItem
            WHERE QuoteId IN :quoteIds
            AND Customization_Line_Item__c = true
            GROUP BY QuoteId
        ];

        System.debug('Aggregate Results Size: ' + results.size());

        Map<Id, Decimal> quoteCostMap = new Map<Id, Decimal>();

        for (AggregateResult ar : results) {
            Id qId = (Id) ar.get('QuoteId');
            Decimal totalCost = (Decimal) ar.get('totalCost');

            System.debug('QuoteId: ' + qId + ' | TotalCost: ' + totalCost);

            quoteCostMap.put(qId, totalCost);
        }

        List<Quote> quotesToUpdate = new List<Quote>();

        for (Id qId : quoteIds) {

            if (quoteCostMap.containsKey(qId)) {

                Decimal valueToUpdate = quoteCostMap.get(qId);

                System.debug('Updating Quote: ' + qId + ' with Cost: ' + valueToUpdate);

                quotesToUpdate.add(new Quote(
                    Id = qId,
                    IPQ_Cost__c = valueToUpdate
                ));

            } else {
                System.debug('No customization QLI found for Quote: ' + qId);
            }
        }

        if (!quotesToUpdate.isEmpty()) {
            update quotesToUpdate;
            System.debug('Quotes updated successfully');
        }

        System.debug('=== FUTURE END ===');
    }
    /**
     * Re-enables Customization Line Items so they can be selected for conversion
     * again. Invoked when their linked Quote Line Item(s) are deleted from a Quote.
     */
    public static void reEnableCustomizationLineItems(Set<Id> cliIds) {

        if (cliIds == null || cliIds.isEmpty()) {
            return;
        }

        // Fetch only the CLIs that are currently marked Converted.
        // Anything already false is a no-op — skip it to save a DML row.
        List<Customization_Line_Item__c> clisToReEnable = [
            SELECT Id, Converted__c
            FROM Customization_Line_Item__c
            WHERE Id IN :cliIds
            AND Converted__c = true
        ];

        if (clisToReEnable.isEmpty()) {
            System.debug('reEnableCustomizationLineItems: nothing to re-enable for ' + cliIds);
            return;
        }

        for (Customization_Line_Item__c cli : clisToReEnable) {
            cli.Converted__c = false;
        }
        update clisToReEnable;
        System.debug('reEnableCustomizationLineItems: re-enabled ' + clisToReEnable.size() + ' CLI(s)');
    }

    /**
     * Validates that non-admin users cannot manually add Customization or ASC Customization products.
     * Customization products can only be added via the CLI-to-QLI conversion process.
     */
    public static void validateCustomizationProductAddition(List<QuoteLineItem> qlis) {
        Id profileId = UserInfo.getProfileId();
        Profile userProfile = [SELECT Name FROM Profile WHERE Id = :profileId LIMIT 1];
        Boolean isAdmin = (userProfile.Name == 'System Administrator' || userProfile.Name == 'RLM System Admin');
        
        if (isAdmin) {
            return;
        }
        
        Set<Id> productIds = new Set<Id>();
        for (QuoteLineItem qli : qlis) {
            if (qli.Product2Id != null) {
                productIds.add(qli.Product2Id);
            }
        }
        
        if (productIds.isEmpty()) {
            return;
        }
        
        Map<Id, Product2> productsMap = new Map<Id, Product2>([
            SELECT Id, Name 
            FROM Product2 
            WHERE Id IN :productIds
        ]);
        
        for (QuoteLineItem qli : qlis) {
            if (qli.Product2Id != null && productsMap.containsKey(qli.Product2Id)) {
                Product2 prod = productsMap.get(qli.Product2Id);
                if (prod.Name == 'Customization' || prod.Name == 'ASC Customization') {
                    Boolean isCLIGenerated = false;
                    if (prod.Name == 'Customization') {
                        isCLIGenerated = (qli.Customization_Line_Item__c == true && qli.Customization_Line_Item_Ref__c != null);
                    } else if (prod.Name == 'ASC Customization') {
                        isCLIGenerated = (qli.Customization_Line_Item__c == true && qli.Is_ASC_Line__c == true);
                    }
                    
                    // if (!isCLIGenerated) {
                    //     qli.addError('Sales users are not allowed to manually add Customization products.');
                    // }
                }
            }
        }
    }
}