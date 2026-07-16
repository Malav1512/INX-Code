try {
    User u = [SELECT Id FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
    License__c lic = [SELECT Id FROM License__c LIMIT 1];
    EmailTemplate temp = [SELECT Id FROM EmailTemplate WHERE DeveloperName = 'LMS_License_Expiry_Template' LIMIT 1];
    
    Messaging.SingleEmailMessage rendered = Messaging.renderStoredEmailTemplate(temp.Id, u.Id, lic.Id);
    System.debug('Rendered Subject: ' + rendered.getSubject());
    System.debug('Rendered Body contains License Name: ' + (rendered.getHtmlBody().contains('LIC-') || rendered.getHtmlBody().contains('LIC')));
    System.debug('Rendered HTML Body: ' + rendered.getHtmlBody().left(500));
} catch (Exception e) {
    System.debug('Error: ' + e.getMessage() + '\n' + e.getStackTraceString());
}
