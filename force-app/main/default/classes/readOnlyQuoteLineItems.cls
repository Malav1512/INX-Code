/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : readOnlyQuoteLineItems
 * Author          : <YourName>
 * Created Date    : Feb 5, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 5, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 5, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class readOnlyQuoteLineItems {

	@AuraEnabled(cacheable=true)
    public static Map<String, Object> getReadOnlyQuoteLineItems(String quoteId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // Find the synced Quote for this Opportunity
            // List<Quote> syncedQuotes = [
            //     SELECT Id, Name, OpportunityId, Status , Quote_Award_Status__c
            //     FROM Quote
            //     WHERE OpportunityId = :opportunityId
            //     AND IsSyncing = true
            //     LIMIT 1
            // ];

            // System.debug('Synced Quotes : ' + syncedQuotes);
            
            // if (syncedQuotes.isEmpty()) {
            //     result.put('success', true);
            //     result.put('syncedQuoteId', null);
            //     // No synced quote means no line items to edit
            //     result.put('isEditable', false); 
            //     result.put('quoteLineItems', new List<Map<String, Object>>());
            //     result.put('totalCount', 0);
            //     result.put('message', 'No synced quote found for this Opportunity.');
            //     return result;
            // }
            
            // Quote syncedQuote = syncedQuotes[0];
            // System.debug('Synced Quote : ' + syncedQuote);
            // System.debug('Synced Quote Status : ' + syncedQuote.Status);
            // Boolean isEditable = (syncedQuote.Status == 'Draft' && syncedQuote.Quote_Award_Status__c == null  || syncedQuote.Status == 'Initial' && syncedQuote.Quote_Award_Status__c == null);
            // System.debug('Is Editable : ' + isEditable);
            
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
                    TotalPrice,
                    CurrencyIsoCode
                FROM QuoteLineItem
                WHERE QuoteId = :quoteId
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
                item.put('TotalPrice', qli.TotalPrice);
                item.put('CurrencyIsoCode', qli.CurrencyIsoCode);
                lineItems.add(item);
            }
            
            result.put('success', true);
            // result.put('syncedQuoteId', syncedQuote.Id);
            // result.put('isEditable', isEditable);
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

}