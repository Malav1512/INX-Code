/**
 * @description Handler class for dynamic Pricebook assignment based on Account attributes
 *              Replaces the Flow: Account_Type_Region_Based_pricebook_Assignment
 *              Logic: Region (BillingCountry) + Account Type + SLA determines Pricebook
 *              Pricebooks are queried dynamically by Name for environment flexibility
 * @author Auto-generated from Flow conversion
 */
public without sharing class PricebookAssignmentHandler {
    
    // Define North America countries
    private static final Set<String> NORTH_AMERICA_COUNTRIES = new Set<String>{
        'United States', 'Canada', 'USA', 'US', 'CA'
    };
    
    // Cache for pricebook name to Id mapping
    private static Map<String, Id> pricebookNameToIdMap;
    
    /**
     * @description Main entry point - assigns pricebook to accounts based on Region, Type, and SLA
     * @param accounts List of Account records to process
     */
    public static void assignPricebooks(List<Id> accountIds) {
        System.debug('=== PricebookAssignmentHandler.assignPricebooks START ===');
        // System.debug('Number of accounts to process: ' + (accounts != null ? accounts.size() : 0));
        
        // if (accounts == null || accounts.isEmpty()) {
        //     System.debug('No accounts to process. Exiting.');
        //     return;
        // }
        list<Account> newAccount = [select Id, Name, BillingCountry, Type, SLA__c, Price_Book_revenue__c from Account where Id in :accountIds];
        
        // Load pricebooks once
        loadPricebooks();
        System.debug('Pricebook cache loaded. Total pricebooks: ' + pricebookNameToIdMap.size());
        System.debug('Available pricebooks: ' + pricebookNameToIdMap.keySet());
        
        for (Account acc : newAccount) {
            System.debug('--- Processing Account: ' + acc.Name + ' ---');
            System.debug('Account Id: ' + acc.Id);
            System.debug('BillingCountry: ' + acc.BillingCountry);
            System.debug('Type: ' + acc.Type);
            System.debug('SLA__c: ' + acc.SLA__c);
            
            String pricebookName = determinePricebookName(acc);
            System.debug('Determined Pricebook Name: ' + pricebookName);
            
            if (String.isNotBlank(pricebookName) && pricebookNameToIdMap.containsKey(pricebookName)) {
                System.debug('Assigning Pricebook: ' + pricebookName + ' to Account: ' + acc.Id + '');
                acc.Price_Book_revenue__c = pricebookNameToIdMap.get(pricebookName);
                System.debug('Assigned Pricebook Id: ' + acc.Price_Book_revenue__c);
            } else {
                System.debug('WARNING: Pricebook not found or name is blank. Pricebook Name: ' + pricebookName);
                System.debug('Pricebook exists in map: ' + pricebookNameToIdMap.containsKey(pricebookName));
            }
        }
        update newAccount;
        
        System.debug('=== PricebookAssignmentHandler.assignPricebooks END ===');
    }
    
    /**
     * @description Loads all required pricebooks into cache
     */
    private static void loadPricebooks() {
        if (pricebookNameToIdMap != null) {
            System.debug('Using cached pricebook map');
            return;
        }
        
        System.debug('Loading pricebooks from database...');
        
        // All possible pricebook names from the flow
        Set<String> pricebookNames = new Set<String>{
            // International SI
            'SI Silver Pricebook',
            'SI Gold Pricebook',
            'SI Platinum Pricebook',
            'SI Pricebook',
            // International Distributor
            'DIST Silver Pricebook',
            'DIST Gold Pricebook',
            'DIST Platinum Pricebook',
            'DIST Pricebook',
            // North America SI
            'NA SI Silver Pricebook',
            'NA SI Gold Pricebook',
            'NA SI Platinum Pricebook',
            'NA SI Pricebook',
            // North America Distributor
            'NA DIST Silver Pricebook',
            'NA DIST Gold Pricebook',
            'NA DIST Platinum Pricebook',
            'NA DIST Pricebook',
            // ACM Pricebooks (North America only)
            'ACM PriceBook',
            'ACM Silver PriceBook',
            'ACM Gold PriceBook',
            'ACM Platinum PriceBook',
            // Standard/Default
            'NA Standard Pricebook',
            'Standard Pricebook'
        };
        
        System.debug('Looking for pricebooks: ' + pricebookNames);
        
        pricebookNameToIdMap = new Map<String, Id>();
        
        for (Pricebook2 pb : [
            SELECT Id, Name 
            FROM Pricebook2 
            WHERE Name IN :pricebookNames 
            AND IsActive = true
        ]) {
            pricebookNameToIdMap.put(pb.Name, pb.Id);
            System.debug('Found Pricebook: ' + pb.Name + ' => ' + pb.Id);
        }
        
        System.debug('Total pricebooks found: ' + pricebookNameToIdMap.size());
        
        // Log missing pricebooks
        for (String pbName : pricebookNames) {
            if (!pricebookNameToIdMap.containsKey(pbName)) {
                System.debug('WARNING: Missing Pricebook: ' + pbName);
            }
        }
    }
    
    /**
     * @description Determines the correct pricebook name based on Region, Account Type, and SLA
     * @param acc The Account record
     * @return The Pricebook Name to assign
     */
    private static String determinePricebookName(Account acc) {
        Boolean isNorthAmerica = isNorthAmericaRegion(acc.BillingCountry);
        String accountType = acc.Type;
        String sla = acc.SLA__c;
        
        System.debug('Is North America: ' + isNorthAmerica);
        
        // Check if North America region (United States or Canada)
        if (isNorthAmerica) {
            String pbName = getNorthAmericaPricebookName(accountType, sla);
            System.debug('North America Pricebook Name: ' + pbName);
            return pbName;
        } else {
            // International or India (default path in flow)
            String pbName = getInternationalPricebookName(accountType, sla);
            System.debug('International Pricebook Name: ' + pbName);
            return pbName;
        }
    }
    
    /**
     * @description Checks if billing country is in North America
     * @param billingCountry The billing country value
     * @return Boolean true if North America
     */
    private static Boolean isNorthAmericaRegion(String billingCountry) {
        if (String.isBlank(billingCountry)) {
            System.debug('BillingCountry is blank - defaulting to International');
            return false;
        }
        Boolean isNA = NORTH_AMERICA_COUNTRIES.contains(billingCountry);
        System.debug('Checking if "' + billingCountry + '" is North America: ' + isNA);
        return isNA;
    }
    
    /**
     * @description Gets pricebook name for North America accounts
     * @param accountType The account type
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getNorthAmericaPricebookName(String accountType, String sla) {
        System.debug('Getting NA Pricebook for Type: ' + accountType + ', SLA: ' + sla);
        
        // Check for System Integrator
        if (accountType == 'System Integrator') {
            return getNASIPricebookName(sla);
        }
        // Check for Distributor
        else if (accountType == 'Distributor') {
            return getNADistributorPricebookName(sla);
        } else if (accountType == 'ACM') {
            return getACMPricebookName(sla); 
        }
        // Default NA Standard Pricebook
        else {
            System.debug('Account Type not SI or Distributor - using NA Standard Pricebook');
            return 'NA Standard Pricebook';
        }
    }
    
    /**
     * @description Gets pricebook name for NA System Integrator based on SLA
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getNASIPricebookName(String sla) {
        System.debug('Getting NA SI Pricebook for SLA: ' + sla);
        
        if (sla == 'Silver') {
            return 'NA SI Silver Pricebook';
        } else if (sla == 'Gold') {
            return 'NA SI Gold Pricebook';
        } else if (sla == 'Platinum') {
            return 'NA SI Platinum Pricebook';
        } else {
            // Default NA SI Pricebook (when SLA is blank)
            System.debug('SLA is blank or unrecognized - using NA SI Pricebook');
            return 'NA SI Pricebook';
        }
    }
    
    /**
     * @description Gets pricebook name for NA Distributor based on SLA
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getNADistributorPricebookName(String sla) {
        System.debug('Getting NA Distributor Pricebook for SLA: ' + sla);
        
        if (sla == 'Silver') {
            return 'NA DIST Silver Pricebook';
        } else if (sla == 'Gold') {
            return 'NA DIST Gold Pricebook';
        } else if (sla == 'Platinum') {
            return 'NA DIST Platinum Pricebook';
        } else {
            // Default NA Distributor Pricebook (when SLA is blank)
            System.debug('SLA is blank or unrecognized - using NA DIST Pricebook');
            return 'NA DIST Pricebook';
        }
    }
    
    private static String getACMPricebookName(String sla) {
        System.debug('Getting ACM Pricebook for SLA: ' + sla);
    
        if (sla == 'Silver') {
            return 'ACM Silver PriceBook';
        }
        else if (sla == 'Gold') {
            return 'ACM Gold PriceBook';
        }
        else if (sla == 'Platinum') {
            return 'ACM Platinum PriceBook';
        }
        else {
            System.debug('SLA is blank or unrecognized - using default ACM PriceBook');
            return 'ACM PriceBook';
        }
    }
    /**
     * @description Gets pricebook name for International accounts
     * @param accountType The account type
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getInternationalPricebookName(String accountType, String sla) {
        System.debug('Getting International Pricebook for Type: ' + accountType + ', SLA: ' + sla);
        
        // Check for System Integrator
        if (accountType == 'System Integrator') {
            return getIntlSIPricebookName(sla);
        }
        // Check for Distributor
        else if (accountType == 'Distributor') {
            return getIntlDistributorPricebookName(sla);
        }
        // Default International Standard Pricebook
        else {
            System.debug('Account Type not SI or Distributor - using Standard Pricebook');
            return 'Standard Pricebook';
        }
    }
    
    /**
     * @description Gets pricebook name for International System Integrator based on SLA
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getIntlSIPricebookName(String sla) {
        System.debug('Getting Intl SI Pricebook for SLA: ' + sla);
        
        if (sla == 'Silver') {
            return 'SI Silver Pricebook';
        } else if (sla == 'Gold') {
            return 'SI Gold Pricebook';
        } else if (sla == 'Platinum') {
            return 'SI Platinum Pricebook';
        } else {
            // Default Intl SI Pricebook (when SLA is blank)
            System.debug('SLA is blank or unrecognized - using SI Pricebook');
            return 'SI Pricebook';
        }
    }
    
    /**
     * @description Gets pricebook name for International Distributor based on SLA
     * @param sla The SLA value
     * @return Pricebook Name
     */
    private static String getIntlDistributorPricebookName(String sla) {
        System.debug('Getting Intl Distributor Pricebook for SLA: ' + sla);
        
        if (sla == 'Silver') {
            return 'DIST Silver Pricebook';
        } else if (sla == 'Gold') {
            return 'DIST Gold Pricebook';
        } else if (sla == 'Platinum') {
            return 'DIST Platinum Pricebook';
        } else {
            // Default Intl Distributor Pricebook (when SLA is blank)
            System.debug('SLA is blank or unrecognized - using DIST Pricebook');
            return 'DIST Pricebook';
        }
    }
    
    /**
     * @description Clears the pricebook cache (useful for testing)
     */
    @TestVisible
    private static void clearCache() {
        System.debug('Clearing pricebook cache');
        pricebookNameToIdMap = null;
    }
}