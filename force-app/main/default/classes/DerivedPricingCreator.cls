public class DerivedPricingCreator {
    @AuraEnabled
    public static void createDerivedPricingRecords(Id productId, Id contributingProductId) {//productid = derived ,contibuting = source 
        // Step 1️⃣ — Fixed values
        String formula = 'TotalPrice * 0.18';
        String derivedPricingScope = 'Transactional';
        String pricingSource = 'Product';
        Datetime effectiveFrom = Datetime.valueOfGmt('2025-10-01 10:33:00');

        // Step 2️⃣ — List of Pricebook IDs
        List<Id> pricebookIds = new List<Id>{
            '01sAq000004GNKvIAO',
            '01sAq000004GSKbIAO',
            '01sAq000004GSKcIAO',
            '01sAq000004GSKdIAO',
            '01sAq000004GSKeIAO',
            '01sAq000004GSKfIAO',
            '01sAq000004GSKgIAO',
            '01sAq000004GSKhIAO',
            '01sAq000004GSKiIAO',
            '01sAq000004GSKjIAO',
            '01sAq000004GSKkIAO',
            '01sAq000004GSKlIAO',
            '01s15000001p5jcAAA',
            '01sAq000004JgAvIAK',
            '01sAq000004JgAwIAK',
            '01sAq000004JgAxIAK',
            '01sAq000004JgAyIAK',
            '01sAq000004JgAzIAK',
            '01sAq000004JgB0IAK',
            '01sAq000004JgB1IAK',
            '01sAq000004JgB2IAK',
            '01sAq000004JgB3IAK',
            '01sAq000004JgB4IAK',
            '01sAq000004JgB5IAK',
            '01sAq000004JgB6IAK',
            '01sAq000004JgB7IAK',
            '01sAq000004JgB8IAK',
            '01sAq000004JgB9IAK',
            '01sAq000004JgBAIA0',
            '01sAq000004JgBBIA0',
            '01sAq000004JgBCIA0'
		};


        // Step 3️⃣ — Query all matching PricebookEntries for this product and Pricebooks
        List<PricebookEntry> pbEntries = [
            SELECT Id, Pricebook2Id, CurrencyIsoCode, Product2Id
            FROM PricebookEntry
            WHERE Product2Id = :productId
            AND Pricebook2Id IN :pricebookIds
        ];

        if (pbEntries.isEmpty()) {
            System.debug('⚠️ No PricebookEntry records found for this product in the given Pricebooks.');
            return;
        }

        // Step 4️⃣ — Fetch existing derived prices to prevent duplicates
        Set<String> existingCombinations = new Set<String>();

        for (PriceBookEntryDerivedPrice existing : [
            SELECT PricebookEntryId, ContributingProductId 
            FROM PriceBookEntryDerivedPrice 
            WHERE PricebookEntryId IN :pbEntries
        ]) {
            // Create a unique key per combination
            existingCombinations.add(existing.PricebookEntryId + '-' + existing.ContributingProductId);
        }

        // Step 5️⃣ — Build new derived pricing records
        List<PriceBookEntryDerivedPrice> recordsToInsert = new List<PriceBookEntryDerivedPrice>();
        for (PricebookEntry pbe : pbEntries) {
            String key = pbe.Id + '-' + contributingProductId;
            if (existingCombinations.contains(key)) {
                System.debug('⚠️ Skipping duplicate for PricebookEntryId ' + pbe.Id + ' and ContributingProductId ' + contributingProductId);
                continue;
            }

            recordsToInsert.add(new PriceBookEntryDerivedPrice(
                CurrencyIsoCode = pbe.CurrencyIsoCode,
                ContributingProductId = contributingProductId,
                PricebookEntryId = pbe.Id,
                DerivedPricingScope = derivedPricingScope,
                EffectiveFrom = effectiveFrom,
                Formula = formula,
                PricingSource = pricingSource,
                PricebookId = pbe.Pricebook2Id
            ));
        }

        // Step 6️⃣ — Insert all new records
        if (!recordsToInsert.isEmpty()) {
            insert recordsToInsert;
            System.debug('✅ Successfully inserted ' + recordsToInsert.size() + ' PriceBookEntryDerivedPrice records.');
        } else {
            System.debug('⚠️ No new records to insert (all already exist).');
        }
    }
}