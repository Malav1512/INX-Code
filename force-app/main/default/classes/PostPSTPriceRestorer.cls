/**
 * @File Name : PostPSTPriceRestorer.cls
 * @Description : Queueable job that restores original UnitPrice, Discount, and Quantity
 *                on newly created QuoteLineItems after the PST API creates them.
 *                This is only enqueued when the pricebook remains the same during clone.
 *                Chain: PostPSTPriceRestorer → PostPSTDefaultChildFixer → CalloutPricingProcedure
 * @Author :
 * @Last Modified By : ChangeMeIn@UserSettingsUnder.SFDoc
 * @Last Modified On : 05-04-2026
 **/
public class PostPSTPriceRestorer implements Queueable {

    private Id quoteId;

    // Original pricing data keyed by old QLI Id
    // Each value map contains: Product2Id, UnitPrice, Discount, Quantity
    private Map<Id, Map<String, Object>> originalPricingByQLI;

    // Fingerprint data for default child fixer (passed through to next job in chain)
    private Map<String, List<Map<String, Object>>> oldDefaultChildFingerprintData;

    public PostPSTPriceRestorer(
        Id quoteId,
        Map<Id, Map<String, Object>> originalPricingByQLI,
        Map<String, List<Map<String, Object>>> oldDefaultChildFingerprintData
    ) {
        this.quoteId = quoteId;
        this.originalPricingByQLI = originalPricingByQLI;
        this.oldDefaultChildFingerprintData = oldDefaultChildFingerprintData;
    }

    public void execute(QueueableContext context) {

        System.debug('=== PostPSTPriceRestorer START for Quote: ' + quoteId + ' ===');

        if (originalPricingByQLI == null || originalPricingByQLI.isEmpty()) {
            System.debug('No original pricing data to restore. Skipping to default child fixer.');
            chainNextJob();
            return;
        }

        // 1. Query ALL new QLIs on the cloned quote
        List<QuoteLineItem> newQLIs = [
            SELECT Id, Product2Id, UnitPrice, Discount, Quantity
            FROM QuoteLineItem
            WHERE QuoteId = :quoteId
            ORDER BY Id ASC
        ];

        if (newQLIs.isEmpty()) {
            System.debug('No QLIs found on new quote. Skipping.');
            chainNextJob();
            return;
        }

        // 2. Build a consumable list of original pricing data grouped by Product2Id
        //    This preserves order for duplicate products
        Map<Id, List<Map<String, Object>>> originalByProduct = new Map<Id, List<Map<String, Object>>>();

        for (Id oldQLIId : originalPricingByQLI.keySet()) {
            Map<String, Object> data = originalPricingByQLI.get(oldQLIId);
            Id prodId = null;
            if (data.get('Product2Id') != null) {
                try { prodId = Id.valueOf(String.valueOf(data.get('Product2Id'))); } catch (Exception e) { /* ignore */ }
            }
            if (prodId != null) {
                if (!originalByProduct.containsKey(prodId)) {
                    originalByProduct.put(prodId, new List<Map<String, Object>>());
                }
                originalByProduct.get(prodId).add(data);
            }
        }

        System.debug('Original pricing grouped by product: ' + JSON.serialize(originalByProduct));

        // 3. Match new QLIs to original data by Product2Id (order-preserving for duplicates)
        List<QuoteLineItem> toUpdate = new List<QuoteLineItem>();

        for (QuoteLineItem newQLI : newQLIs) {
            List<Map<String, Object>> availableEntries = originalByProduct.get(newQLI.Product2Id);

            if (availableEntries == null || availableEntries.isEmpty()) {
                System.debug('No original pricing found for product: ' + newQLI.Product2Id + ' (may be a default child)');
                continue;
            }

            // Consume the first available entry (preserves order)
            Map<String, Object> origData = availableEntries.remove(0);

            Decimal origUnitPrice = origData.get('UnitPrice') != null
                ? Decimal.valueOf(String.valueOf(origData.get('UnitPrice')))
                : null;

            Decimal origDiscount = origData.get('Discount') != null
                ? Decimal.valueOf(String.valueOf(origData.get('Discount')))
                : null;

            Decimal origQuantity = origData.get('Quantity') != null
                ? Decimal.valueOf(String.valueOf(origData.get('Quantity')))
                : null;

            // Check if any field needs updating
            Boolean needsUpdate = false;
            QuoteLineItem updateQLI = new QuoteLineItem(Id = newQLI.Id);

            if (origUnitPrice != null && origUnitPrice != newQLI.UnitPrice) {
                updateQLI.UnitPrice = origUnitPrice;
                needsUpdate = true;
            }

            if (origDiscount != newQLI.Discount) {
                updateQLI.Discount = origDiscount;
                needsUpdate = true;
            }

            if (origQuantity != null && origQuantity != newQLI.Quantity) {
                updateQLI.Quantity = origQuantity;
                needsUpdate = true;
            }

            if (needsUpdate) {
                toUpdate.add(updateQLI);
                System.debug('Will restore pricing on QLI ' + newQLI.Id + 
                    ' | UnitPrice: ' + newQLI.UnitPrice + ' → ' + origUnitPrice +
                    ' | Discount: ' + newQLI.Discount + ' → ' + origDiscount +
                    ' | Quantity: ' + newQLI.Quantity + ' → ' + origQuantity);
            }
        }

        // 4. Perform DML update
        if (!toUpdate.isEmpty()) {
            System.debug('Restoring original pricing on ' + toUpdate.size() + ' QLIs');
            update toUpdate;
        } else {
            System.debug('No pricing changes needed - all QLIs already match original values');
        }

        // 5. Chain to PostPSTDefaultChildFixer
        chainNextJob();

        System.debug('=== PostPSTPriceRestorer END ===');
    }

    /**
     * Chain to PostPSTDefaultChildFixer (which in turn chains to CalloutPricingProcedure)
     */
    private void chainNextJob() {
        if (!Test.isRunningTest()) {
            System.enqueueJob(new PostPSTDefaultChildFixer(
                quoteId,
                oldDefaultChildFingerprintData
            ));
        }
    }
}