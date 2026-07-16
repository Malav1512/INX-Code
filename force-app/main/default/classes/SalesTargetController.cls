public with sharing class SalesTargetController {
    /**
     * @description Retrieves Sales Target records for a specific year.
     * @param year The year to filter by (e.g., '2026').
     * @return List of Sales_Target__c records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Sales_Target__c> getSalesTargets(String year) {
    //    System.debug(LoggingLevel.ERROR, '=== getSalesTargets STARTED ===');
    //    System.debug(LoggingLevel.ERROR, 'Input year parameter: ' + year);
        
        if (String.isBlank(year)) {
            year = '2026'; // Default to 2026 as per requirement
         //   System.debug(LoggingLevel.ERROR, 'Year was blank, defaulted to: ' + year);
        }

          //  System.debug(LoggingLevel.ERROR, 'About to execute SOQL query...');
            
            List<Sales_Target__c> results = [
                SELECT Id, 
                       Sales_Reps__c, Sales_Reps__r.Name,
                       Quarter_1__c, Q1_Achievement__c,
                       Quarter_2__c, Q2_Achievement__c,
                       Quarter_3__c, Q3_Achievement__c,
                       Quarter_4__c, Q4_Achievement__c,
                       Annual_Target__c, Annual_Achieved__c, Year__c
                FROM Sales_Target__c
                WHERE Year__c = :year
                WITH USER_MODE
                ORDER BY Sales_Reps__r.Name ASC
            ];
            
          //  System.debug(LoggingLevel.ERROR, 'SOQL query completed');
          //  System.debug(LoggingLevel.ERROR, 'Number of records found: ' + results.size());
         //   System.debug(LoggingLevel.ERROR, 'Results: ' + results);
          //  System.debug(LoggingLevel.ERROR, '=== getSalesTargets COMPLETED ===');
            
            return results;

    }
}