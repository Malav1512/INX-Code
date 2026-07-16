/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 01-29-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class QuoteInfoService {

    /* ============================================================
       📌 SERVICE CLASS FOR FETCHING QUOTE + QLI + ACCOUNT/PB DATA
       Used by LWC: QuoteCloneAction
       Clean logs, null safe, consistent response maps
       ============================================================ */

    /* ------------------------------------------------------------
       GET QUOTE DETAILS
       ------------------------------------------------------------ */
    @AuraEnabled
    public static Quote getQuoteDetails(Id quoteId) {
        System.debug('➡ Input QuoteId: ' + quoteId);

        if (quoteId == null) {
            System.debug('❌ ERROR: quoteId is NULL');
            return null;
        }

        try {
            Quote q = [SELECT Id,Name,OpportunityId,QuoteAccountId,Pricebook2Id,CurrencyIsoCode,ExpirationDate,Status,Review_Requested_for__c,
                End_Customer__c,Quote_Award_Status__c,Additional__c,Quote_Status_Date__c,Tax,LumpsumDiscount__c,ShippingHandling,
                ContactId,Phone,Email,Fax,BillingName,BillingStreet,BillingCity,BillingState,BillingPostalCode,BillingCountry,
                ShippingName,ShippingStreet,ShippingCity,ShippingState,ShippingPostalCode,ShippingCountry,Notes__c
                FROM Quote WHERE Id = :quoteId LIMIT 1];

            System.debug('📌 Loaded Quote Record: ' + JSON.serializePretty(q));
            return q;
            
        } catch (Exception ex) {
            System.debug('❌ EXCEPTION in getQuoteDetails(): ' + ex.getMessage());
            return null;
        }
    }

        @AuraEnabled
        public static Map<String, Object> getQuoteDetailsMap(Id quoteId) {
            System.debug('Input QuoteId: ' + quoteId);

            if (quoteId == null) {
                System.debug('ERROR: quoteId is NULL');
                return null;
            }

            try {
                Quote q = [
                    SELECT Id, Name,Opportunity.Name, OpportunityId, QuoteAccountId, AccountId,Account.Name,Pricebook2Id, CurrencyIsoCode, ExpirationDate, Status,
                        Review_Requested_for__c, End_Customer__c, Quote_Award_Status__c,Additional__c, Quote_Status_Date__c, Tax, LumpsumDiscount__c,
                        ShippingHandling, ContactId, Phone, Email, Fax,BillingName, BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                        ShippingName, ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry, Notes__c
                    FROM Quote WHERE Id = :quoteId LIMIT 1];
                // If no quote found, q will be null → handle it
                if (q == null) {
                    System.debug('No Quote found for Id: ' + quoteId);
                    return null;
                }
                Map<String, Object> result = new Map<String, Object>{
                    'Id' => q.Id,
                    'Name' => q.Opportunity.Name,
                    'OpportunityId' => q.OpportunityId,
                    'QuoteAccountId' => q.QuoteAccountId,
                    'AccountId' => q.AccountId,
                    'Pricebook2Id' => q.Pricebook2Id,
                    'CurrencyIsoCode' => q.CurrencyIsoCode,
                    'ExpirationDate' => q.ExpirationDate,
                    'Status' => q.Status,
                    'Review_Requested_for__c' => q.Review_Requested_for__c,
                    'End_Customer__c' => q.End_Customer__c,
                    'Quote_Award_Status__c' => q.Quote_Award_Status__c,
                    'Additional__c' => q.Additional__c,
                    'Quote_Status_Date__c' => q.Quote_Status_Date__c,
                    'Tax' => q.Tax,
                    'LumpsumDiscount__c' => q.LumpsumDiscount__c,
                    'ShippingHandling' => q.ShippingHandling,
                    'ContactId' => q.ContactId,
                    'Phone' => q.Phone,
                    'Email' => q.Email,
                    'Fax' => q.Fax,
                    'AccountName' => q.Account.Name,
                    'BillingName' => q.BillingName,
                    'BillingStreet' => q.BillingStreet,
                    'BillingCity' => q.BillingCity,
                    'BillingState' => q.BillingState,
                    'BillingPostalCode' => q.BillingPostalCode,
                    'BillingCountry' => q.BillingCountry,
                    'ShippingName' => q.ShippingName,
                    'ShippingStreet' => q.ShippingStreet,
                    'ShippingCity' => q.ShippingCity,
                    'ShippingState' => q.ShippingState,
                    'ShippingPostalCode' => q.ShippingPostalCode,
                    'ShippingCountry' => q.ShippingCountry,
                    'Notes__c' => q.Notes__c
                };

                System.debug('Returning Map with ' + result.size() + ' fields');
                return result;

            } catch (QueryException qe) {
                System.debug('QueryException: No record found or access denied for Quote Id: ' + quoteId);
                System.debug('Message: ' + qe.getMessage());
                return null;
            } catch (Exception ex) {
                System.debug('Unexpected Exception in getQuoteDetailsMap: ' + ex.getMessage());
                System.debug('Stack: ' + ex.getStackTraceString());
                return null;
            }
        }

    /* ------------------------------------------------------------
       GET QUOTE LINE ITEMS
       ------------------------------------------------------------ */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getQuoteLineItems(Id quoteId) {
        System.debug('➡ Input QuoteId: ' + quoteId);

        List<Map<String, Object>> output = new List<Map<String, Object>>();

        if (quoteId == null) {
            System.debug('❌ ERROR: quoteId is NULL');
            return output;
        }

        List<QuoteLineItem> qlis;

        try {
            qlis = [SELECT Id, Product2Id, PricebookEntryId, Quantity, UnitPrice,StartDate, EndDate, Discount, SubscriptionTerm,
                       BillingFrequency,Product_Name__c, Product_Description__c /*,SortOrder*/
                FROM QuoteLineItem WHERE QuoteId = :quoteId ORDER BY CreatedDate ASC /*ORDER BY SortOrder ASC*/];

            System.debug('📌 Loaded QLIs: ' + JSON.serializePretty(qlis));

        } catch (Exception ex) {
            System.debug('❌ ERROR in getQuoteLineItems(): ' + ex.getMessage());
            return output;
        }

        for (QuoteLineItem qli : qlis) {
            Map<String, Object> row = new Map<String, Object>();

            row.put('Id', qli.Id);
            row.put('Product2Id', qli.Product2Id);
            row.put('PricebookEntryId', qli.PricebookEntryId);
            row.put('Quantity', qli.Quantity);
            row.put('UnitPrice', qli.UnitPrice);

            row.put('StartDate', qli.StartDate != null ? String.valueOf(qli.StartDate) : null);
            row.put('EndDate', qli.EndDate != null ? String.valueOf(qli.EndDate) : null);

            row.put('Discount', qli.Discount);
            row.put('SubscriptionTerm', qli.SubscriptionTerm);
            row.put('BillingFrequency', qli.BillingFrequency);
            
            // Change For Product Name and Description
            row.put('Product_Name__c', qli.Product_Name__c);
            row.put('Product_Description__c', qli.Product_Description__c);
            //row.put('SortOrder', qli.SortOrder);

            System.debug('📌 Mapped QLI Row: ' + JSON.serializePretty(row));
            output.add(row);
        }

        System.debug('📌 Final QLI Payload: ' + JSON.serializePretty(output));
        return output;
    }


    /* ------------------------------------------------------------
       GET PRICEBOOK FROM ACCOUNT
       ------------------------------------------------------------ */
    @AuraEnabled(cacheable=true)
    public static String getPricebookFromAccount(String accountId) {

        if (String.isBlank(accountId)) {
            System.debug('❌ accountId is NULL/BLANK');
            return null;
        }
        try {
            Account acc = [SELECT Price_Book_revenue__c,BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                        ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry
                FROM Account WHERE Id = :accountId LIMIT 1];

            System.debug('📌 Found Pricebook2Id: ' + acc.Price_Book_revenue__c);
            return acc.Price_Book_revenue__c;
        } catch (Exception ex) {
            System.debug('❌ ERROR fetching Pricebook from Account: ' + ex.getMessage());
            return null;
        }
    }

    @AuraEnabled(cacheable=true)
public static Account getAccountDetails(Id accountId) {  // ← Renamed + better param type

    if (String.isBlank(accountId)) {
        System.debug('accountId is NULL/BLANK');
        return null;
    }

    try {
        Account acc = [SELECT Name,Price_Book_revenue__c, BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                   ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry
            FROM Account WHERE Id = :accountId LIMIT 1];

        return acc;
    } catch (Exception ex) {
        System.debug('ERROR: ' + ex.getMessage());
        throw new AuraHandledException('Failed to load account details.');
    }
}

    /* ------------------------------------------------------------
       GET CURRENCY FROM OPPORTUNITY
       ------------------------------------------------------------ */
    @AuraEnabled(cacheable=true)
    public static String getCurrencyFromOpportunity(String opportunityId) {
        if (String.isBlank(opportunityId)) {
            System.debug('❌ opportunityId is NULL/BLANK');
            return null;
        }
        try {
            Opportunity opp = [SELECT CurrencyIsoCode FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            return opp.CurrencyIsoCode;

        } catch (Exception ex) {
            System.debug('❌ ERROR fetching Opportunity Currency: ' + ex.getMessage());
            return null;
        }
    }
}