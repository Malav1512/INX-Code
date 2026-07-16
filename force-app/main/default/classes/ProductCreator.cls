public class ProductCreator {

    public class QuoteToProductRequest {
        @InvocableVariable(label='QuoteId' required=true)
        public Id quoteId;
        
        @InvocableVariable(label='PricebookId' required=true)
        public Id pricebookId;
    }

    @InvocableMethod(label='Add License QLI to Quote')
    public static List<Id> createProduct(List<QuoteToProductRequest> requests) {
        
        Set<Id> quoteIds = new Set<Id>();
        Set<Id> pricebookIds = new Set<Id>();

        for (QuoteToProductRequest req : requests) {
            quoteIds.add(req.quoteId);
            pricebookIds.add(req.pricebookId);
        }

        if (quoteIds.isEmpty()) return new List<Id>();

        // Fetch Quotes
        Map<Id, Quote> quotesMap = new Map<Id, Quote>([
            SELECT Id, CurrencyIsoCode
            FROM Quote
            WHERE Id IN :quoteIds
        ]);

        // Fetch Product
        Product2 targetProduct = [
            SELECT Id, Name, Description
            FROM Product2
            WHERE Name = 'IXM WEB SERVER LICENSE' ORDER BY CreatedDate DESC 
            LIMIT 1 
        ];

        // Collect all currencies for bulk PBE query
        Set<String> currencies = new Set<String>();
        for (Quote q : quotesMap.values()) {
            if (q.CurrencyIsoCode != null) currencies.add(q.CurrencyIsoCode);
        }

        // Fetch PBE for given product + pricebookId (from flow) + quote currency
        List<PricebookEntry> pbeList = [
            SELECT Id, Product2Id, Pricebook2Id, CurrencyIsoCode, UnitPrice
            FROM PricebookEntry
            WHERE Product2Id = :targetProduct.Id
            AND Pricebook2Id IN :pricebookIds
            AND CurrencyIsoCode IN :currencies
            AND IsActive = true
        ];

        // Build lookup map: pricebookId + '_' + currency
        Map<String, PricebookEntry> pbeMap = new Map<String, PricebookEntry>();
        for (PricebookEntry pbe : pbeList) {
            String key = pbe.Pricebook2Id ;
            pbeMap.put(key, pbe);
        }

        List<QuoteLineItem> newQlisToInsert = new List<QuoteLineItem>();
        List<Id> newQliIds = new List<Id>();

        List<Id> finalQuoteIds = new List<Id>();
        // Build QLI records
        for (QuoteToProductRequest req : requests) {
            Quote q = quotesMap.get(req.quoteId);

            if (q == null) continue;

            // Build key using the PricebookId passed from Flow
            String key = req.pricebookId;

            PricebookEntry matchedPbe = pbeMap.get(key);

            if (matchedPbe == null) {
                System.debug('❌ No PricebookEntry found for Product ' + targetProduct.Id +
                             ' PB=' + req.pricebookId + ' Currency=' + q.CurrencyIsoCode +
                             ' (key=' + key + ')');
                continue;
            }

            System.debug('✔ PBE Found: ' + matchedPbe.Id);
            
            // Capture quote ID for pricing job
            if (!finalQuoteIds.contains(q.Id)) {
                finalQuoteIds.add(q.Id);
            }

            QuoteLineItem newQli = new QuoteLineItem(
                QuoteId = q.Id,
                Product2Id = targetProduct.Id,
                PricebookEntryId = matchedPbe.Id,
                Quantity = 1,
                UnitPrice = matchedPbe.UnitPrice,
                Product_Name__c = targetProduct.Name,
                Product_Description__c = targetProduct.Description
            );
	
            System.debug('Added QLI' + newQli);

            newQlisToInsert.add(newQli);
        }

        // Insert QLIs
        if (!newQlisToInsert.isEmpty()) {
            insert newQlisToInsert;
            for (QuoteLineItem qli : newQlisToInsert) newQliIds.add(qli.Id);
        }

		// 🔥 Call Pricing Job for the Quote
        if (!finalQuoteIds.isEmpty()) {
            System.enqueueJob(new CalloutPricingProcedure(finalQuoteIds[0]));
        }

        return newQliIds;
    }
}