Case c = [SELECT Id, CaseNumber, Status, ContactId, Cause_Code__c, Defect_Code__c FROM Case WHERE Id = '500Aq00000jz9ngIAA'];
System.debug('--- CASE DETAILS ---');
System.debug('CaseNumber: ' + c.CaseNumber);
System.debug('ContactId: ' + c.ContactId);
System.debug('Cause_Code__c: ' + c.Cause_Code__c);
System.debug('Defect_Code__c: ' + c.Defect_Code__c);
System.debug('--- END ---');
