String query = 'SELECT Error_Message__c FROM Integration_Log__c ORDER BY CreatedDate DESC LIMIT 10';
System.debug('Integration_Log__c size: ' + Database.query(query).size());
for(SObject log : Database.query(query)) {
    System.debug('Log: ' + log.get('Error_Message__c'));
}
