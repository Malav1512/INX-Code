try {
    License__c lic = new License__c(
        Server__c = 'a0Z5i000000xXYZ', // mock id
        ModuleId__c = 1,
        ModuleName__c = 'Test Module',
        LicenseTypeName__c = 'Sub',
        LicenseKey__c = 'key123',
        Volume__c = 10
    );
    insert lic;
    System.debug('SUCCESS');
} catch (Exception e) {
    System.debug('ERROR: ' + e.getMessage());
}
