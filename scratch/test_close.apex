Contact con = [SELECT Id FROM Contact LIMIT 1];
Case c = [SELECT Id, ContactId, Cause_Code__c, Defect_Code__c, Status, AccountId FROM Case WHERE Id = '500Aq00000jz9ngIAA' LIMIT 1];
c.ContactId = con.Id;
c.Status = 'Closed';
if (String.isBlank(c.Cause_Code__c)) {
    c.Cause_Code__c = 'Closed by partner via Portal.';
}
if (String.isBlank(c.Defect_Code__c)) {
    c.Defect_Code__c = 'Other';
}
update c;
System.debug('SUCCESSFULLY CLOSED!');
