public with sharing class CustomerTicketReportController {
    @AuraEnabled(cacheable=true)
    public static List<TicketWrapper> getCustomerTicketReport(String statusFilter, String priorityFilter){
        Id accountId = [SELECT AccountId FROM User WHERE Id = :UserInfo.getUserId()].AccountId;
        Map<Id, String> accountMap = new Map<Id, String>();
        for(Partner_Enduser_Relationship__c relationship : [SELECT Id, End_User_Account__c, End_User_Account__r.Name FROM Partner_Enduser_Relationship__c WHERE Partner_Account__c = :accountId]){
            accountMap.put(relationship.End_User_Account__c, relationship.End_User_Account__r.Name);
        }
        system.debug('Account Map: ' + accountMap);
        for(account acc : [SELECT Id, Name FROM Account ]){
            accountMap.put(acc.Id, acc.Name);
        }
        
        Set<Id> accountMapKeys = accountMap.keySet();
        String query = 'SELECT Id, Status, Priority, End_User__c FROM Case WHERE Status IN (\'Open\', \'Closed\', \'Pending\', \'Resolved\', \'New\') AND End_User__c IN :accountMapKeys';
        
        if (String.isNotBlank(statusFilter)) {
            query += ' AND Status = :statusFilter';
        }
        if (String.isNotBlank(priorityFilter)) {
            query += ' AND Priority = :priorityFilter';
        }
        query += ' ORDER BY End_User_Name__c';
        
        Map<String, TicketWrapper> customerMap = new Map<String, TicketWrapper>();
        for (Case cs : Database.query(query)) {
            String customerKey = cs.End_User__c != null ? cs.End_User__c: '';
            TicketWrapper customer = customerMap.containsKey(customerKey)
                ? customerMap.get(customerKey)
                : new TicketWrapper(accountMap.get(cs.End_User__c));

            if (cs.Status == 'New') {
                customer.newcase++;
            } else if (cs.Status == 'Open') {
                customer.open++;
            }else if (cs.Status == 'Resolved') {
                customer.resolved++;
            } else if (cs.Status == 'Closed') {
                customer.closed++;
            } else if (cs.Status == 'Pending') {
                customer.pending++;
            }

            customer.total++;
            customerMap.put(customerKey, customer);
        }

        for (TicketWrapper customer : customerMap.values()) {
            if (customer.total > 0) {
                customer.resolution = ((Decimal)customer.resolved + (Decimal)customer.closed) / (Decimal)customer.total ;
                customer.resolutionbar = customer.resolution * 100;
            }
        }
        system.debug('Customer Map: ' + customerMap);
        return customerMap.values();
    }

    public class TicketWrapper {
        @AuraEnabled public String customer;
        @AuraEnabled public Integer total;
        @AuraEnabled public Integer newcase;
        @AuraEnabled public Integer open;
        @AuraEnabled public Integer pending;
        @AuraEnabled public Integer resolved;
        @AuraEnabled public Integer closed;
        @AuraEnabled public Decimal resolution;
        @AuraEnabled public Decimal resolutionbar;
        public TicketWrapper(String customer) {
            this.customer = customer;
            total = 0;
            newcase = 0;
            open = 0;
            pending = 0;
            resolved = 0;
            closed = 0;
            resolution = 0;
            resolutionbar = 0;
        }
    }
}