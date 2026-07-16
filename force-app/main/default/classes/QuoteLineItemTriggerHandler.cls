public class QuoteLineItemTriggerHandler {

    // Recursion guard — prevents infinite loop when assignSortOrder updates QLIs
    //private static Boolean sortOrderAssigned = false;

   public static void setSubscriptionTerm(List<QuoteLineItem> newItems) {

    System.debug('=== ENTERING setSubscriptionTerm ===');

    Set<Id> productIds = new Set<Id>();
    Set<Id> quoteIds = new Set<Id>();

    for (QuoteLineItem qli : newItems) {
        if (qli.Product2Id != null) productIds.add(qli.Product2Id);
        if (qli.QuoteId != null) quoteIds.add(qli.QuoteId);
    }

    // ---------------------------------------------------------------
    // Fetch Selling Models
    // ---------------------------------------------------------------
    Id monthlyFeeModelId;
    Id annualFeeModelId;

    for (ProductSellingModel sm : [
        SELECT Id, Name
        FROM ProductSellingModel
        WHERE Name IN ('Monthly Fee', 'Annual Fee')
    ]) {
        if (sm.Name == 'Monthly Fee') monthlyFeeModelId = sm.Id;
        if (sm.Name == 'Annual Fee') annualFeeModelId = sm.Id;
    }

    if (monthlyFeeModelId == null || annualFeeModelId == null) {
        System.debug('Required SellingModels missing — exiting');
        return;
    }

    // ---------------------------------------------------------------
    // Fetch Pricebooks
    // ---------------------------------------------------------------
    Map<String, Id> pbNameToId = new Map<String, Id>();

    for (Pricebook2 pb : [
        SELECT Id, Name
        FROM Pricebook2
        WHERE Name IN (
            'HONEYWELL Pricebook',
            'Lenel 2 Year Warranty Pricebook',
            'Genetec 2 Year Warranty Pricebook',
            'Soudisoft 2 Year Warranty Pricebook',
            'Alsahar 3 Year Warranty Pricebook'
        )
    ]) {
        pbNameToId.put(pb.Name, pb.Id);
    }

    Id honeywellPBId = pbNameToId.get('HONEYWELL Pricebook');
    Id alsaharPBId   = pbNameToId.get('Alsahar 3 Year Warranty Pricebook');

    Set<Id> warrantyPBIds = new Set<Id>{
        pbNameToId.get('Lenel 2 Year Warranty Pricebook'),
        pbNameToId.get('Genetec 2 Year Warranty Pricebook'),
        pbNameToId.get('Soudisoft 2 Year Warranty Pricebook')
    };
    warrantyPBIds.remove(null);

    if (honeywellPBId == null || (warrantyPBIds.isEmpty() && alsaharPBId == null)) {
        System.debug('Required Pricebooks missing — exiting');
        return;
    }

    // ---------------------------------------------------------------
    // Valid Pricebooks
    // ---------------------------------------------------------------
    Set<Id> validPBIds = new Set<Id>();
    validPBIds.add(honeywellPBId);
    validPBIds.addAll(warrantyPBIds);
    if (alsaharPBId != null) validPBIds.add(alsaharPBId);

    // ---------------------------------------------------------------
    // Fetch Quotes
    // ---------------------------------------------------------------
    Map<Id, Id> quoteToPB = new Map<Id, Id>();

    for (Quote q : [
        SELECT Id, Pricebook2Id
        FROM Quote
        WHERE Id IN :quoteIds
        AND Pricebook2Id IN :validPBIds
    ]) {
        quoteToPB.put(q.Id, q.Pricebook2Id);
    }

    if (quoteToPB.isEmpty()) {
        System.debug('No matching quotes found — exiting');
        return;
    }

    // ---------------------------------------------------------------
    // Fetch Products
    // ---------------------------------------------------------------
    Set<Id> validProductIds = new Set<Id>();

    for (Product2 p : [
        SELECT Id, Family
        FROM Product2
        WHERE Id IN :productIds
        AND Family IN ('Enterprise', 'Industrial')
    ]) {
        validProductIds.add(p.Id);
    }

    if (validProductIds.isEmpty()) {
        System.debug('No matching products found — exiting');
        return;
    }

    // ---------------------------------------------------------------
    // Main Logic
    // ---------------------------------------------------------------
    List<Id> finalQuoteIds = new List<Id>();

    for (QuoteLineItem qli : newItems) {

        if (qli.QuoteId == null ||
            !validProductIds.contains(qli.Product2Id) ||
            !quoteToPB.containsKey(qli.QuoteId)) {
            continue;
        }

        Id pbId = quoteToPB.get(qli.QuoteId);

        // Monthly Fee — Honeywell
        if (qli.ProductSellingModelId == monthlyFeeModelId &&
            pbId == honeywellPBId) {

            qli.SubscriptionTerm = 30;
            qli.EndDate = null;
            finalQuoteIds.add(qli.QuoteId);
        }

        // Annual Fee — Lenel/Genetec/Soudisoft → 2 Years
        else if (qli.ProductSellingModelId == annualFeeModelId &&
                 warrantyPBIds.contains(pbId)) {

            qli.SubscriptionTerm = 2;
            qli.EndDate = null;
            finalQuoteIds.add(qli.QuoteId);
        }

        // Annual Fee — Alsahar → 3 Years
        else if (qli.ProductSellingModelId == annualFeeModelId &&
                 pbId == alsaharPBId) {

            qli.SubscriptionTerm = 3;
            qli.EndDate = null;
            finalQuoteIds.add(qli.QuoteId);
        }
    }

    System.debug('Final QuoteIds: ' + finalQuoteIds);

    // ---------------------------------------------------------------
    // Enqueue Job
    // ---------------------------------------------------------------
    if (!finalQuoteIds.isEmpty()) {
        System.enqueueJob(new CalloutPricingProcedure(finalQuoteIds[0]));
    }

    System.debug('=== EXITING setSubscriptionTerm ===');
}
    /**
     * Automatically assigns SortOrder values to all QLIs for the affected Quote(s).
     * Called from the after-insert trigger context.
     *
     * Algorithm (mirrors the LWC quoteLineItemSorter logic):
     *  1. Query ALL QLIs for each affected Quote.
     *  2. Separate parents (ParentQuoteLineItemId == null) from children.
     *  3. Walk parent → children → next parent, assigning SortOrder in multiples of 10.
     *  4. Only update records whose SortOrder actually changed.
     */
    public static Boolean isQueueableUpdate = false;
    private static Boolean sortOrderAssigned = false;
    private static Set<Id> enqueuedQuotes = new Set<Id>();
    public static void assignSortOrder(List<QuoteLineItem> newItems) {
        //System.debug('Lineitems '+ newItems);
        System.debug('Assign sortorder');
        if (sortOrderAssigned) {
            return;
        }
    
        sortOrderAssigned = true;
    
        // Set<Id> quoteIds = new Set<Id>();
    
        // for (QuoteLineItem qli : newItems) {
        //     if (qli.QuoteId != null) {
        //         quoteIds.add(qli.QuoteId);
        //     }
        // }
    
        // for (Id qId : quoteIds) {
    
        //     if (!enqueuedQuotes.contains(qId)) {
        //         enqueuedQuotes.add(qId);
        //         System.enqueueJob(new QLISortQueueable(qId, 0));
        //     }
        // }

        Map<Id, List<Id>> quoteToNewQLIs = new Map<Id, List<Id>>();

        for (QuoteLineItem qli : newItems) {

            if (qli.QuoteId == null) continue;

            if (!quoteToNewQLIs.containsKey(qli.QuoteId)) {
                quoteToNewQLIs.put(qli.QuoteId, new List<Id>());
            }

            quoteToNewQLIs.get(qli.QuoteId).add(qli.Id);
        }

        for (Id qId : quoteToNewQLIs.keySet()) {

            if (!enqueuedQuotes.contains(qId)) {

                enqueuedQuotes.add(qId);

                System.enqueueJob(
                    new QLISortQueueable(
                        qId,
                        quoteToNewQLIs.get(qId)   //  PASS NEW IDS
                    )
                );
            }
        }
    }
}