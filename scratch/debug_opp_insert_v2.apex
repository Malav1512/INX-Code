// Debug v2: Test Opportunity insert WITH Opportunity_tagging__c
// to find any remaining required fields
Account acc = new Account(Name = 'DEBUG_V2_' + String.valueOf(System.now().getTime()));
Database.DmlOptions dml = new Database.DmlOptions();
dml.DuplicateRuleHeader.AllowSave = true;
Database.insert(acc, dml);

Server__c srv = new Server__c(
    Name       = 'Debug-Srv-V2',
    Account__c = acc.Id,
    ServerId__c = 888002,
    IsActive__c = true
);
insert srv;

License__c lic = new License__c(
    Name                          = 'DEBUG-LIC-V2',
    Server__c                     = srv.Id,
    DateExpires__c                = DateTime.now().addMonths(2),
    Renewal_Opportunity_Window__c = 3
);
insert lic;

Opportunity opp = new Opportunity(
    Name                   = 'ASC Renewal - DEBUG-LIC-V2 - test',
    AccountId              = acc.Id,
    Type                   = 'Existing Business',
    StageName              = 'Prospect',
    CloseDate              = Date.today().addMonths(2),
    Opportunity_tagging__c = 'Enterprise',
    License__c             = lic.Id
);

Database.SaveResult sr = Database.insert(opp, false);
if (sr.isSuccess()) {
    System.debug('### SUCCESS: Opp inserted = ' + sr.getId());
} else {
    for (Database.Error err : sr.getErrors()) {
        System.debug('### ERROR STATUS: ' + err.getStatusCode());
        System.debug('### ERROR MSG:    ' + err.getMessage());
        System.debug('### ERROR FIELDS: ' + err.getFields());
    }
}
