/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : oldQuoteController
 * Author          : <YourName>
 * Created Date    : Feb 4, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 4, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 4, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class oldQuoteController {

	 @AuraEnabled(cacheable=true)
public static Map<Id, PricebookEntry> getPricebookEntriesForProducts(Id pricebookId, List<Id> productIds, String currencyIsoCode) {
    return new Map<Id, PricebookEntry>([
        SELECT Id, Product2Id, UnitPrice, CurrencyIsoCode 
        FROM PricebookEntry 
        WHERE Pricebook2Id = :pricebookId 
        AND Product2Id IN :productIds 
        AND CurrencyIsoCode = :currencyIsoCode 
        AND IsActive = true
    ]);
}

    @AuraEnabled(cacheable=false)
 public static Opportunity getOpportunityDetails(Id opportunityId) {
     try {
         Opportunity opp = [
             SELECT Id, Name, AccountId,
                    Account.Name,End_Customer__c,End_Customer__r.Name,
                    Account.ShippingStreet, Account.ShippingCity, Account.ShippingState,
                    Account.ShippingPostalCode, Account.ShippingCountry,
                    Pricebook2.Id, Pricebook2.Name,CurrencyIsoCode 
             FROM Opportunity
             WHERE Id = :opportunityId
             LIMIT 1
         ];
         return opp;
     } catch (Exception e) {
         throw new AuraHandledException('Error retrieving Opportunity: ' + e.getMessage());
     }
 }
 
    @AuraEnabled(cacheable=false)
 public static Account getAccountDetails(Id accountId) {
     try {
         Account acc = [
             SELECT Id, Name,ShippingStreet,ShippingCity, ShippingState,
                    ShippingPostalCode,ShippingCountry,BillingCity,BillingCountry,
                    BillingState,BillingStreet,BillingPostalCode,Price_Book__c,Price_Book__r.Name
             FROM Account
             WHERE Id = :accountId
             LIMIT 1
         ];
         return acc;
     } catch (Exception e) {
         throw new AuraHandledException('Error retrieving Account details: ' + e.getMessage());
     }
 }
     @AuraEnabled(cacheable=false)
    public static Quote getQuoteById(String quoteId) {
        try {
            return [
                SELECT Id, Name, ExpirationDate, Status, Review_Requested_for__c, Additional__c,
                    Lump_Sum_Discount__c, ContactId, BillingName, BillingCountry, BillingStreet,
                    BillingCity, BillingState, BillingPostalCode, ShippingName, ShippingCountry,
                    ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, OpportunityId,
                    AccountId, QuoteAccountId, QuoteAccount.Name,
                    Pricebook2Id, Opportunity.Name, Account.Name, Pricebook2.Name,
                    Discount_Display_Type__c, End_Customer__c, End_Customer__r.Name
                FROM Quote
                WHERE Id = :quoteId
                LIMIT 1
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving Quote: ' + e.getMessage());
        }
    }
 
     @AuraEnabled
     public static Id createQuote(Map<String, Object> quoteData) {
         try {
             Quote newQuote = new Quote(
                 Name = (String)quoteData.get('Name'),
                 QuoteAccountId= (Id)quoteData.get('AccountId'),
                 End_Customer__c=(Id)quoteData.get('endCustomerId'),
                 ExpirationDate = quoteData.get('ExpirationDate') != null ? Date.valueOf((String)quoteData.get('ExpirationDate')) : null,
                 OpportunityId = (Id)quoteData.get('OpportunityId'),
                 Status = (String)quoteData.get('Status'),
                 Review_Requested_for__c = (String)quoteData.get('Review_Requested_for__c'),
                 Additional__c = (String)quoteData.get('Additional__c'),
                 Lump_Sum_Discount__c = quoteData.get('Lump_Sum_Discount__c') != null ? Boolean.valueOf(quoteData.get('Lump_Sum_Discount__c')) : false,
                 ContactId = (Id)quoteData.get('ContactId'),
                 BillingName = (String)quoteData.get('BillingName'),
                 BillingCountry = (String)quoteData.get('BillingCountry'),
                 BillingStreet = (String)quoteData.get('BillingStreet'),
                 BillingCity = (String)quoteData.get('BillingCity'),
                 BillingState = (String)quoteData.get('BillingState'), // Picklist field
                 BillingPostalCode = (String)quoteData.get('BillingPostalCode'),
                 ShippingName = (String)quoteData.get('ShippingName'),
                 ShippingCountry = (String)quoteData.get('ShippingCountry'),
                 ShippingStreet = (String)quoteData.get('ShippingStreet'),
                 ShippingCity = (String)quoteData.get('ShippingCity'),
                 ShippingState = (String)quoteData.get('ShippingState'), // Picklist field
                 ShippingPostalCode = (String)quoteData.get('ShippingPostalCode'),
                 Pricebook2Id = (String) quoteData.get('Pricebook2Id'),
                 Discount_Display_Type__c = (String)quoteData.get('Discount_Display_Type__c')
             );
 
             insert newQuote;
             return newQuote.Id;
         } catch (Exception e) {
             throw new AuraHandledException('Error creating Quote: ' + e.getMessage());
         }
     }
 
    @AuraEnabled
 public static Id updateQuote(Map<String, Object> quoteData, Id quoteId) {
     try {
         // Fetch the existing quote to retain the original OpportunityId
         Quote existingQuote = [SELECT Id, OpportunityId FROM Quote WHERE Id = :quoteId LIMIT 1];
 
         // Update only the allowed fields
         existingQuote.Name = (String)quoteData.get('Name');
        existingQuote.QuoteAccountId= (Id)quoteData.get('AccountId');
        if(quoteData.get('endCustomerId') != null){
            existingQuote.End_Customer__c=(Id)quoteData.get('endCustomerId');
        }
         existingQuote.ExpirationDate = quoteData.get('ExpirationDate') != null ? Date.valueOf((String)quoteData.get('ExpirationDate')) : null;
         existingQuote.Status = (String)quoteData.get('Status');
         existingQuote.Review_Requested_for__c = (String)quoteData.get('Review_Requested_for__c');
         existingQuote.Additional__c = (String)quoteData.get('Additional__c');
         existingQuote.Lump_Sum_Discount__c = quoteData.get('Lump_Sum_Discount__c') != null ? Boolean.valueOf(quoteData.get('Lump_Sum_Discount__c')) : false;
         existingQuote.ContactId = (Id)quoteData.get('ContactId');
         existingQuote.BillingName = (String)quoteData.get('BillingName');
         existingQuote.BillingCountry = (String)quoteData.get('BillingCountry');
         existingQuote.BillingStreet = (String)quoteData.get('BillingStreet');
         existingQuote.BillingCity = (String)quoteData.get('BillingCity');
         existingQuote.BillingState = (String)quoteData.get('BillingState');
         existingQuote.BillingPostalCode = (String)quoteData.get('BillingPostalCode');
         existingQuote.ShippingName = (String)quoteData.get('ShippingName');
         existingQuote.ShippingCountry = (String)quoteData.get('ShippingCountry');
         existingQuote.ShippingStreet = (String)quoteData.get('ShippingStreet');
         existingQuote.ShippingCity = (String)quoteData.get('ShippingCity');
         existingQuote.ShippingState = (String)quoteData.get('ShippingState');
         existingQuote.ShippingPostalCode = (String)quoteData.get('ShippingPostalCode');
         existingQuote.Pricebook2Id = (String) quoteData.get('Pricebook2Id');
         existingQuote.Discount_Display_Type__c = (String)quoteData.get('Discount_Display_Type__c');
         update existingQuote;
         return existingQuote.Id;
     } catch (Exception e) {
         system.debug('error' + e.getMessage());
         throw new AuraHandledException('Error updating Quote: ' + e.getMessage());
     }
 }
 
     @AuraEnabled
     public static String saveQuote(Quote quoteRecord) {
         try {
             upsert quoteRecord;
             return quoteRecord.Id;
         } catch (Exception e) {
             throw new AuraHandledException('Error saving Quote: ' + e.getMessage());
         }
     }
      @AuraEnabled
     public static void deleteQuote(Id quoteId) {
         Quote quote = new Quote(Id = quoteId);
         delete quote;
     }
     @AuraEnabled
     public static Quote getEditQuoteById(String quoteId) {
     try {
         return [
             SELECT Id, Name, ExpirationDate, Status, Review_Requested_for__c, Additional__c,
                    Lump_Sum_Discount__c, ContactId, BillingName, BillingCountry, BillingStreet,
                    BillingCity, BillingState, BillingPostalCode, ShippingName, ShippingCountry,
                    ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, OpportunityId,
                    QuoteAccountId,Pricebook2Id,Opportunity.Name, QuoteAccount.Name,CurrencyIsoCode,Pricebook2.Name,
                    End_Customer__c,End_Customer__r.Name
             FROM Quote
             WHERE Id = :quoteId
             LIMIT 1
         ];
     } catch (Exception e) {
         throw new AuraHandledException('Error retrieving Quote: ' + e.getMessage());
     }
 }
 
 // Replace the existing syncQuoteLineItems method with this updated version

@AuraEnabled(cacheable=false)
public static ValidationResultWrapper syncQuoteLineItems(
    Id quoteId,
    List<QuoteLineItemWrapper> itemsToInsert,
    List<QuoteLineItemWrapper> itemsToUpdate,
    List<String> itemsToDelete
) {
    ValidationResultWrapper result = new ValidationResultWrapper();
    result.isSuccess = true;
    result.errors = new List<ValidationError>();
    
    try {
        // Validate quoteId
        if (quoteId == null) {
            throw new AuraHandledException('Quote ID is required.');
        }

        // Step 1: Delete Quote Line Items
        if (itemsToDelete != null && !itemsToDelete.isEmpty()) {
            List<QuoteLineItem> itemsToDeleteRecords = [
                SELECT Id FROM QuoteLineItem 
                WHERE Id IN :itemsToDelete AND QuoteId = :quoteId 
                WITH SECURITY_ENFORCED
            ];
            if (!itemsToDeleteRecords.isEmpty()) {
                delete itemsToDeleteRecords;
            }
        }

        // Step 2: Update existing Quote Line Items using Database.update with allOrNone=false
        List<QuoteLineItem> quoteLineItemsToUpdate = new List<QuoteLineItem>();
        Map<Integer, String> indexToProductNameMap = new Map<Integer, String>();
        
        if (itemsToUpdate != null && !itemsToUpdate.isEmpty()) {
            Set<Id> updateIds = new Set<Id>();
            for (Integer i = 0; i < itemsToUpdate.size(); i++) {
                QuoteLineItemWrapper wrapper = itemsToUpdate[i];
                
                // Validate wrapper
                if (wrapper.Id == null && wrapper.Product2Id == null && 
                    wrapper.PricebookEntryId == null && wrapper.UnitPrice == null && 
                    wrapper.Quantity == null && wrapper.productName == null) {
                    throw new AuraHandledException('Invalid update item at index ' + i + ': All fields are null.');
                }
                
                // Validate Id format
                Id itemId;
                try {
                    itemId = (Id)wrapper.Id;
                    if (itemId.getSObjectType() != QuoteLineItem.SObjectType) {
                        throw new AuraHandledException('Id is not a QuoteLineItem ID.');
                    }
                    updateIds.add(itemId);
                } catch (Exception e) {
                    throw new AuraHandledException('Invalid update item at index ' + i + ': Invalid Id ' + wrapper.Id + ': ' + e.getMessage());
                }
            }

            // Verify QuoteLineItems exist and are accessible
            List<QuoteLineItem> existingItems = [
                SELECT Id, QuoteId, Product2Id, PricebookEntryId 
                FROM QuoteLineItem 
                WHERE Id IN :updateIds AND QuoteId = :quoteId 
                WITH SECURITY_ENFORCED
            ];
            Map<Id, QuoteLineItem> existingItemsMap = new Map<Id, QuoteLineItem>(existingItems);
            
            // Validate Quote's Pricebook2Id
            Quote quote = [
                SELECT Id, Pricebook2Id 
                FROM Quote 
                WHERE Id = :quoteId 
                WITH SECURITY_ENFORCED 
                LIMIT 1
            ];

            for (Integer i = 0; i < itemsToUpdate.size(); i++) {
                QuoteLineItemWrapper wrapper = itemsToUpdate[i];
                Id itemId = (Id)wrapper.Id;

                if (!existingItemsMap.containsKey(itemId)) {
                    throw new AuraHandledException('Invalid update item at index ' + i + ': QuoteLineItem with Id ' + wrapper.Id + ' does not exist or is not accessible.');
                }

                QuoteLineItem existingItem = existingItemsMap.get(itemId);
                if (existingItem.QuoteId != quoteId) {
                    throw new AuraHandledException('Invalid update item at index ' + i + ': QuoteLineItem ' + wrapper.Id + ' does not belong to Quote ' + quoteId + '.');
                }

                QuoteLineItem qli = new QuoteLineItem(
                    Id = wrapper.Id,
                    QuoteId = quoteId,
                    Product2Id = wrapper.Product2Id,
                    Product_Name__c = wrapper.productName,
                    PricebookEntryId = wrapper.PricebookEntryId,
                    UnitPrice = wrapper.UnitPrice,
                    Quantity = wrapper.Quantity,
                    Discount = wrapper.Discount,
                    Product_Description__c = wrapper.productDescription,
                    SortOrder = wrapper.orderNumber != null ? Integer.valueOf(wrapper.orderNumber) : null,
                    Is_Cloned__c = wrapper.isCloned != null ? wrapper.isCloned : false
                );
                quoteLineItemsToUpdate.add(qli);
                indexToProductNameMap.put(i, wrapper.productName);
            }

            if (!quoteLineItemsToUpdate.isEmpty()) {
                // Use Database.update with allOrNone=false to get all errors
                Database.SaveResult[] updateResults = Database.update(quoteLineItemsToUpdate, false);
                
                // Check for errors
                for (Integer i = 0; i < updateResults.size(); i++) {
                    Database.SaveResult sr = updateResults[i];
                    if (!sr.isSuccess()) {
                        for (Database.Error err : sr.getErrors()) {
                            ValidationError validationError = new ValidationError();
                            validationError.rowIndex = i;
                            validationError.productName = indexToProductNameMap.get(i);
                            validationError.errorMessage = err.getMessage();
                            validationError.errorType = String.valueOf(err.getStatusCode());
                            result.errors.add(validationError);
                            result.isSuccess = false;
                        }
                    }
                }
            }
        }

        // Step 3: Insert new Quote Line Items using Database.insert with allOrNone=false
        List<QuoteLineItem> quoteLineItemsToInsert = new List<QuoteLineItem>();
        Map<Integer, String> insertIndexToProductNameMap = new Map<Integer, String>();
        
        if (itemsToInsert != null && !itemsToInsert.isEmpty()) {
            Quote quote = [
                SELECT Id, Pricebook2Id 
                FROM Quote 
                WHERE Id = :quoteId 
                WITH SECURITY_ENFORCED 
                LIMIT 1
            ];
            
            for (Integer i = 0; i < itemsToInsert.size(); i++) {
                QuoteLineItemWrapper wrapper = itemsToInsert[i];

                QuoteLineItem qli = new QuoteLineItem(
                    QuoteId = quoteId,
                    Product2Id = wrapper.Product2Id,
                    Product_Name__c = wrapper.productName,
                    PricebookEntryId = wrapper.PricebookEntryId,
                    UnitPrice = wrapper.UnitPrice,
                    Quantity = wrapper.Quantity,
                    Discount = wrapper.Discount,
                    Product_Description__c = wrapper.productDescription,
                    SortOrder = wrapper.orderNumber != null ? Integer.valueOf(wrapper.orderNumber) : null,
                    Is_Cloned__c = wrapper.isCloned != null ? wrapper.isCloned : false
                );
                quoteLineItemsToInsert.add(qli);
                insertIndexToProductNameMap.put(i, wrapper.productName);
            }

            if (!quoteLineItemsToInsert.isEmpty()) {
                // Use Database.insert with allOrNone=false to get all errors
                Database.SaveResult[] insertResults = Database.insert(quoteLineItemsToInsert, false);
                
                // Check for errors
                for (Integer i = 0; i < insertResults.size(); i++) {
                    Database.SaveResult sr = insertResults[i];
                    if (!sr.isSuccess()) {
                        for (Database.Error err : sr.getErrors()) {
                            ValidationError validationError = new ValidationError();
                            validationError.rowIndex = i;
                            validationError.productName = insertIndexToProductNameMap.get(i);
                            validationError.errorMessage = err.getMessage();
                            validationError.errorType = String.valueOf(err.getStatusCode());
                            result.errors.add(validationError);
                            result.isSuccess = false;
                        }
                    }
                }
            }
        }

        // If there are any errors, throw a structured exception
        if (!result.isSuccess) {
            throw new AuraHandledException(JSON.serialize(result));
        }

        return result;

    } catch (AuraHandledException e) {
        // Re-throw AuraHandledException as-is
        throw e;
    } catch (Exception e) {
        String errorMsg = 'Error syncing quote line items: ' + e.getMessage() + '\nStack trace: ' + e.getStackTraceString();
        throw new AuraHandledException(errorMsg);
    }
}

// Wrapper class for validation results
public class ValidationResultWrapper {
    @AuraEnabled public Boolean isSuccess { get; set; }
    @AuraEnabled public List<ValidationError> errors { get; set; }
}

// Wrapper class for individual validation errors
public class ValidationError {
    @AuraEnabled public Integer rowIndex { get; set; }
    @AuraEnabled public String productName { get; set; }
    @AuraEnabled public String errorMessage { get; set; }
    @AuraEnabled public String errorType { get; set; }
}
 
public class QuoteLineItemWrapper {
    @AuraEnabled public String Id { get; set; }
    @AuraEnabled public String QuoteId { get; set; }
    @AuraEnabled public String Product2Id { get; set; }
    @AuraEnabled public String PricebookEntryId { get; set; }
    @AuraEnabled public String productName { get; set; }
    @AuraEnabled public Decimal UnitPrice { get; set; }
    @AuraEnabled public Decimal Quantity { get; set; }
    @AuraEnabled public Decimal Discount { get; set; }
    @AuraEnabled public String productDescription { get; set; }
    @AuraEnabled public Integer orderNumber { get; set; }
    @AuraEnabled public Boolean isCloned { get; set; }
}
 
 
     @AuraEnabled
     public static void replaceAllQuoteLineItems(String quoteId, List<Map<String, Object>> itemsToInsert) {
         try {
             // Validate inputs
             if (String.isBlank(quoteId)) {
                 throw new AuraHandledException('Quote ID is required.');
             }
             if (itemsToInsert == null) {
                 throw new AuraHandledException('Items to insert cannot be null.');
             }
 
             // Delete all existing QuoteLineItems
             List<QuoteLineItem> existingItems = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId];
             if (!existingItems.isEmpty()) {
                 delete existingItems;
             }
 
             // Prepare and insert new QuoteLineItems
             List<QuoteLineItem> newItems = new List<QuoteLineItem>();
             for (Integer i = 0; i < itemsToInsert.size(); i++) {
                 Map<String, Object> item = itemsToInsert[i];
 
                 // Validate required fields
                 if (!item.containsKey('PricebookEntryId') || String.isBlank((String)item.get('PricebookEntryId'))) {
                     throw new AuraHandledException('PricebookEntryId is missing for item at row ' + i);
                 }
                 if (!item.containsKey('UnitPrice') || item.get('UnitPrice') == null) {
                     throw new AuraHandledException('UnitPrice is missing or invalid for item at row ' + i);
                 }
                 if (!item.containsKey('Quantity') || item.get('Quantity') == null) {
                     throw new AuraHandledException('Quantity is missing or invalid for item at row ' + i);
                 }
 
                 QuoteLineItem qli = new QuoteLineItem();
                 qli.QuoteId = quoteId;
                 qli.PricebookEntryId = (String)item.get('PricebookEntryId');
                 qli.Product2Id = item.containsKey('Product2Id') ? (String)item.get('Product2Id') : null;
                 qli.Product_Name__c = item.containsKey('productName') ? (String)item.get('productName') : null;
                 qli.UnitPrice = Decimal.valueOf(String.valueOf(item.get('UnitPrice')));
                 qli.Quantity = Integer.valueOf(item.get('Quantity'));
                 qli.Discount = item.containsKey('Discount') && item.get('Discount') != null ? Decimal.valueOf(String.valueOf(item.get('Discount'))) : null;
                 qli.Product_Description__c = item.containsKey('productDescription') ? (String)item.get('productDescription') : null;
                 qli.Order__c = item.containsKey('orderNumber') ? Integer.valueOf(item.get('orderNumber')) : i + 1;
                 qli.SortOrder=item.containsKey('orderNumber') ? Integer.valueOf(item.get('orderNumber')) : i + 1;
 
                 newItems.add(qli);
             }
 
             // Insert new QuoteLineItems
             if (!newItems.isEmpty()) {
                // System.debug('newItems==>'+JSON.serialize(newItems));
                 insert newItems;
             }
 
         } catch (Exception e) {
            String errorMessage = e.getMessage();
             if (e.getTypeName() == 'System.DmlException') {
                 errorMessage = e.getDmlMessage(0);
                 //if (errorMessage.contains('Proposed Price can not be less than List Price')) {
                    // Integer rowIndex = newItems.size() > 0 ? newItems.size() - 1 : 0;
                     //errorMessage = 'Proposed Price can not be less than List Price at row ' + rowIndex;
                 //}
             }
            throw new AuraHandledException(errorMessage);
         }
     }
 }