/**
 * @description       : Controller for Quote Line Items component.
 *                      Wraps QuoteLineItem records to expose computed display
 *                      properties (effectiveListPrice, isBelowListPrice) so that
 *                      the Visualforce template contains zero business logic.
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 04-28-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public class QuoteLineItemsController {

    public Id internalQuoteId {
        get { return internalQuoteId; }
        set {
            internalQuoteId = value;
            loadSortedLineItems();
        }
    }

    public Quote quoteRecord { get; set; }
    public List<QuoteLineItemWrapper> sortedLineItems { get; set; }

    public QuoteLineItemsController() {
        sortedLineItems = new List<QuoteLineItemWrapper>();
        // Do not load items here since quoteId isn't set yet
    }

    private void loadSortedLineItems() {
        if (internalQuoteId == null) {
            System.debug('Quote ID is null in loadSortedLineItems');
            return;
        }

        List<QuoteLineItem> items = [
            SELECT Id, Product_Name__c, ListPrice, UnitPrice, Quantity, Discount,
                   Discount__c, Unit_Price__c, TotalPrice, SortOrder,
                   Customization_Line_Item__c, Customization_line_item_price__c
            FROM QuoteLineItem
            WHERE QuoteId = :internalQuoteId
            ORDER BY SortOrder ASC
        ];

        sortedLineItems = new List<QuoteLineItemWrapper>();
        for (QuoteLineItem qli : items) {
            sortedLineItems.add(new QuoteLineItemWrapper(qli));
        }
    }

    /**
     * @description Wrapper around QuoteLineItem that exposes computed display
     *              properties, keeping all conditional logic out of the VF template.
     */
    public class QuoteLineItemWrapper {

        public QuoteLineItem item { get; private set; }

        /**
         * Returns Customization_line_item_price__c when the line is a customization
         * item (and the value is populated); otherwise falls back to standard ListPrice.
         * This is the value shown in the "List Price" column of the table.
         */
        public Decimal effectiveListPrice {
            get {
                if (item.Customization_Line_Item__c && item.Customization_line_item_price__c != null) {
                    return item.Customization_line_item_price__c;
                }
                return item.ListPrice;
            }
        }

        /**
         * Drives red-row highlighting. Compares Unit_Price__c against whichever
         * price is actually displayed in the List Price column so the colour logic
         * stays consistent with what the user sees.
         */
        public Boolean isBelowListPrice {
            get {
                return item.Unit_Price__c != null && item.Unit_Price__c < effectiveListPrice;
            }
        }

        public QuoteLineItemWrapper(QuoteLineItem lineItem) {
            this.item = lineItem;
        }
    }
}