trigger PortalNotificationTrigger on Portal_Notification__c (after insert) {
    List<Portal_Notification__c> licenseExpiryNotifs = new List<Portal_Notification__c>();
    List<Portal_Notification__c> customerTransferredNotifs = new List<Portal_Notification__c>();
    
    for (Portal_Notification__c notif : Trigger.new) {
        if (notif.Type__c != null && 
            (notif.Type__c.equalsIgnoreCase('License') || notif.Type__c.equalsIgnoreCase('ASC')) && 
            notif.Title__c != null && 
            (notif.Title__c.equalsIgnoreCase('License Expiring Soon') || 
             notif.Title__c.equalsIgnoreCase('ASC Expiring Soon') || 
             notif.Title__c.equalsIgnoreCase('License Expired')) && 
            notif.User__c != null && 
            notif.Target_Record_Id__c != null) {
            
            licenseExpiryNotifs.add(notif);
        } else if (notif.Type__c != null && notif.Type__c.equalsIgnoreCase('Customer') &&
                   notif.Title__c != null && notif.Title__c.equalsIgnoreCase('Customer Transferred') &&
                   notif.User__c != null) {
            customerTransferredNotifs.add(notif);
        }
    }
    
    if (!licenseExpiryNotifs.isEmpty()) {
        List<LMSEmailService.EmailRequest> emailRequests = new List<LMSEmailService.EmailRequest>();
        for (Portal_Notification__c notif : licenseExpiryNotifs) {
            emailRequests.add(new LMSEmailService.EmailRequest(notif.User__c, notif.Target_Record_Id__c));
        }
        try {
            LMSEmailService.sendBulkEmailUsingTemplate('LMS_License_Expiry_Template', emailRequests);
        } catch (Exception e) {
            System.debug('Error sending license expiry emails: ' + e.getMessage());
        }
    }
    
    if (!customerTransferredNotifs.isEmpty()) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        Id oweaId = null;
        List<OrgWideEmailAddress> oweaList = [
            SELECT Id 
            FROM OrgWideEmailAddress 
            WHERE Address = 'order@invixium.com' 
            LIMIT 1
        ];
        if (!oweaList.isEmpty()) {
            oweaId = oweaList[0].Id;
        } else {
            oweaList = [
                SELECT Id 
                FROM OrgWideEmailAddress 
                WHERE IsAllowAllProfiles = true 
                LIMIT 1
            ];
            if (!oweaList.isEmpty()) {
                oweaId = oweaList[0].Id;
            }
        }
        
        for (Portal_Notification__c notif : customerTransferredNotifs) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(notif.User__c);
            mail.setSubject('Customer Transferred');
            mail.setHtmlBody('<p>Hello,</p><p>' + notif.Body__c + '</p><p>Best regards,<br/>Invixium Portal Team</p>');
            mail.setSaveAsActivity(false);
            if (oweaId != null) {
                mail.setOrgWideEmailAddressId(oweaId);
            }
            emails.add(mail);
        }
        
        if (!emails.isEmpty()) {
            try {
                Messaging.sendEmail(emails);
            } catch (Exception e) {
                System.debug('Error sending customer transfer emails: ' + e.getMessage());
            }
        }
    }
}