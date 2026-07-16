public with sharing class SalesTargetsController {

    @AuraEnabled(cacheable=true)
    public static List<Sales_Target__c> getSalesTargets() {
        return [
            SELECT
                Id,
                Sales_Reps__r.Name,
                Quarter_1__c,
                Q1_Achievement__c,
                Quarter_2__c,
                Q2_Achievement__c,
                Quarter_3__c,
                Q3_Achievement__c,
                Quarter_4__c,
                Q4_Achievement__c,
                Annual_Target__c,
                Annual_Achieved__c
            FROM Sales_Target__c
            WHERE Year__c = '2026'
            ORDER BY Sales_Reps__r.Name ASC
        ];
    }
}