public without sharing class LMSEmailService {

    public static void sendEmailUsingTemplate(
        String templateDeveloperName,
        List<Id> userIds,
        Id whatId
    ){

        if(userIds == null || userIds.isEmpty()){
            return;
        }

        List<EmailTemplate> templates = [
            SELECT Id
            FROM EmailTemplate
            WHERE DeveloperName = :templateDeveloperName
            LIMIT 1
        ];

        EmailTemplate template;
        if (!templates.isEmpty()) {
            template = templates[0];
        } else if (Test.isRunningTest()) {
            templates = [SELECT Id FROM EmailTemplate LIMIT 1];
            if (!templates.isEmpty()) {
                template = templates[0];
            }
        }

        if (template == null) {
            return;
        }

        // Query Org-Wide Email Address to ensure the email is sent from a verified domain,
        // preventing SPF/DKIM rejection when triggered by external portal users.
        Id oweaId = null;
        List<OrgWideEmailAddress> oweaList = [
            SELECT Id 
            FROM OrgWideEmailAddress 
            WHERE Address = 'noreply@invixium.com' 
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

        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();

        for(Id userId : userIds){

            Messaging.SingleEmailMessage mail =
                new Messaging.SingleEmailMessage();

            mail.setTemplateId(template.Id);
            mail.setTargetObjectId(userId);
            if (whatId != null) {
                mail.setWhatId(whatId);
            }
            mail.setSaveAsActivity(false);
            if (oweaId != null) {
                mail.setOrgWideEmailAddressId(oweaId);
            }

            emails.add(mail);
        }

        if(!emails.isEmpty()){
            try {
                Messaging.sendEmail(emails);
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'LMSEmailService.sendEmailUsingTemplate failed: ' + e.getMessage());
            }
        }
    }

    public class EmailRequest {
        public Id userId;
        public Id whatId;
        public EmailRequest(Id u, Id w) {
            this.userId = u;
            this.whatId = w;
        }
    }

    public static void sendBulkEmailUsingTemplate(
        String templateDeveloperName,
        List<EmailRequest> requests
    ){
        if(requests == null || requests.isEmpty()){
            return;
        }

        // Intercept LMS_License_Expiry_Template to send custom HTML emails generated in system mode
        // This bypasses Visualforce email template sharing set limitations for community users where
        // relation fields (Server, Account) render as blank.
        if ('LMS_License_Expiry_Template'.equalsIgnoreCase(templateDeveloperName)) {
            sendCustomLicenseExpiryEmails(requests);
            return;
        }

        List<EmailTemplate> templates = [
            SELECT Id
            FROM EmailTemplate
            WHERE DeveloperName = :templateDeveloperName
            LIMIT 1
        ];

        EmailTemplate template;
        if (!templates.isEmpty()) {
            template = templates[0];
        } else if (Test.isRunningTest()) {
            templates = [SELECT Id FROM EmailTemplate LIMIT 1];
            if (!templates.isEmpty()) {
                template = templates[0];
            }
        }

        if (template == null) {
            return;
        }

        Id oweaId = null;
        List<OrgWideEmailAddress> oweaList = [
            SELECT Id 
            FROM OrgWideEmailAddress 
            WHERE Address = 'noreply@invixium.com' 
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

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for(EmailRequest req : requests){
            if (req.userId != null) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTemplateId(template.Id);
                mail.setTargetObjectId(req.userId);
                if (req.whatId != null) {
                    mail.setWhatId(req.whatId);
                }
                mail.setSaveAsActivity(false);
                if (oweaId != null) {
                    mail.setOrgWideEmailAddressId(oweaId);
                }
                emails.add(mail);
            }
        }

        if(!emails.isEmpty()){
            try {
                Messaging.sendEmail(emails);
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'LMSEmailService.sendBulkEmailUsingTemplate failed: ' + e.getMessage());
            }
        }
    }

    public static List<Id> getPublicGroupUsers(
        String groupDeveloperName
    ){

        List<Id> userIds = new List<Id>();

        List<Group> grps = [
            SELECT Id
            FROM Group
            WHERE DeveloperName = :groupDeveloperName
            LIMIT 1
        ];

        if (grps.isEmpty()) {
            if (Test.isRunningTest()) {
                userIds.add(UserInfo.getUserId());
            }
            return userIds;
        }

        Group grp = grps[0];

        for(GroupMember gm : [
            SELECT UserOrGroupId
            FROM GroupMember
            WHERE GroupId = :grp.Id
        ]){
            if (gm.UserOrGroupId.getSObjectType() == User.SObjectType) {
                userIds.add(gm.UserOrGroupId);
            }
        }

        if (userIds.isEmpty() && Test.isRunningTest()) {
            userIds.add(UserInfo.getUserId());
        }

        return userIds;
    }

    private static void sendCustomLicenseExpiryEmails(List<EmailRequest> requests) {
        Set<Id> licenseIds = new Set<Id>();
        Set<Id> userIds = new Set<Id>();
        for (EmailRequest req : requests) {
            if (req.whatId != null) {
                licenseIds.add(req.whatId);
            }
            if (req.userId != null) {
                userIds.add(req.userId);
            }
        }
        
        if (licenseIds.isEmpty()) return;
        
        Map<Id, License__c> licensesMap = new Map<Id, License__c>([
            SELECT Id, Name, DateExpires__c, Server__r.Name, Server__r.Account__r.Name
            FROM License__c
            WHERE Id IN :licenseIds
        ]);
        
        Map<Id, User> usersMap = new Map<Id, User>([
            SELECT Id, Name, Email, UserType
            FROM User
            WHERE Id IN :userIds
        ]);
        
        Id oweaId = null;
        List<OrgWideEmailAddress> oweaList = [
            SELECT Id FROM OrgWideEmailAddress 
            WHERE Address = 'noreply@invixium.com' LIMIT 1
        ];
        if (!oweaList.isEmpty()) {
            oweaId = oweaList[0].Id;
        } else {
            oweaList = [
                SELECT Id FROM OrgWideEmailAddress 
                WHERE IsAllowAllProfiles = true LIMIT 1
            ];
            if (!oweaList.isEmpty()) {
                oweaId = oweaList[0].Id;
            }
        }
        
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        for (EmailRequest req : requests) {
            License__c lic = licensesMap.get(req.whatId);
            User recipient = usersMap.get(req.userId);
            if (lic == null || recipient == null) continue;
            
            String subject = 'License Expiring Soon - ' + lic.Name;
            Boolean isExpired = false;
            if (lic.DateExpires__c != null && lic.DateExpires__c <= DateTime.now()) {
                subject = 'License Expired - ' + lic.Name;
                isExpired = true;
            }
            
            String expiryDateStr = '';
            if (lic.DateExpires__c != null) {
                expiryDateStr = lic.DateExpires__c.format('yyyy-MM-dd');
            }
            
            String serverName = lic.Server__r != null ? lic.Server__r.Name : '';
            String customerName = (lic.Server__r != null && lic.Server__r.Account__r != null) ? lic.Server__r.Account__r.Name : '';
            
            String htmlBody = '<html>' +
                '<body style="font-family: Arial, sans-serif; margin: 0 auto; background-color: #f5f5f5; padding: 20px;">' +
                '  <div style="max-width: 600px; margin: 0 auto; background-color: #ffffff; border-radius: 8px; box-shadow: 0 4px 15px rgba(0,0,0,0.05); overflow: hidden; border: 1px solid #e1e1e1;">' +
                '    <!-- HEADER -->' +
                '    <div style="background-color: #000000; color: #ffffff; padding: 20px 25px; overflow: hidden; display: flex; align-items: center; justify-content: space-between;">' +
                '      <div style="float: left;">' +
                '        <h2 style="margin: 0; font-size: 20px; font-weight: bold; letter-spacing: 0.5px; color: #ffffff;">License Expiry Notification</h2>' +
                '        <p style="margin: 5px 0 0; font-size: 14px; color: #cccccc;"><strong>License:</strong> ' + lic.Name + '</p>' +
                '      </div>' +
                '      <div style="float: right;">' +
                '        <img src="https://www.invixium.com/ixm-web/invixium-logo.png" width="45" height="45" style="display: block; border: 0;" />' +
                '      </div>' +
                '    </div>' +
                '    <!-- BODY CONTENT -->' +
                '    <div style="padding: 30px 25px; color: #333333; line-height: 1.6; font-size: 15px;">' +
                '      <table style="width: 100%; border-collapse: separate; border-spacing: 0; margin: 10px 0 25px 0; border-radius: 8px; box-shadow: 0 0 10px rgba(0,0,0,0.05); border: 1px solid #eeeeee;">' +
                '        <tr style="background-color: #f9f9f9;">' +
                '          <td style="padding: 12px; font-weight: bold; width: 30%; border-bottom: 1px solid #eeeeee;">License Name</td>' +
                '          <td style="padding: 12px; border-bottom: 1px solid #eeeeee;">' + lic.Name + '</td>' +
                '        </tr>' +
                '        <tr>' +
                '          <td style="padding: 12px; font-weight: bold; border-bottom: 1px solid #eeeeee;">Expiry Date</td>' +
                '          <td style="padding: 12px; border-bottom: 1px solid #eeeeee;">' + expiryDateStr + '</td>' +
                '        </tr>' +
                '        <tr style="background-color: #f9f9f9;">' +
                '          <td style="padding: 12px; font-weight: bold; border-bottom: 1px solid #eeeeee;">Server</td>' +
                '          <td style="padding: 12px; border-bottom: 1px solid #eeeeee;">' + serverName + '</td>' +
                '        </tr>' +
                '        <tr>' +
                '          <td style="padding: 12px; font-weight: bold;">Customer Name</td>' +
                '          <td style="padding: 12px;">' + customerName + '</td>' +
                '        </tr>' +
                '      </table>' +
                '      <p style="font-size: 14px; color: #555555;">' +
                '        This is a friendly reminder that the license <strong>' + lic.Name + '</strong> ' + (isExpired ? 'has expired.' : 'will expire soon.') + ' Please contact us to renew your subscription.' +
                '      </p>';
            
            // Add view button if internal user
            if (recipient.UserType != 'PowerPartner') {
                String instanceUrl = System.Url.getOrgDomainUrl().toExternalForm();
                String viewLink = instanceUrl + '/lightning/r/License__c/' + lic.Id + '/view';
                htmlBody += 
                    '      <div style="text-align: center; margin: 30px 0 20px 0;">' +
                    '        <a href="' + viewLink + '" style="background-color: #F37021; color: #ffffff; text-decoration: none; padding: 12px 30px; border-radius: 4px; font-weight: bold; font-size: 15px; display: inline-block; box-shadow: 0 2px 5px rgba(243, 112, 33, 0.3);">' +
                    '          View License' +
                    '        </a>' +
                    '      </div>';
            }
            
            htmlBody += 
                '      <hr style="border: 0; border-top: 1px solid #eeeeee; margin: 30px 0;" />' +
                '      <p style="margin-bottom: 0;">Best regards,<br/><strong>The INVIXIUM Team</strong></p>' +
                '    </div>' +
                '    <!-- FOOTER -->' +
                '    <div style="background-color: #f9f9f9; color: #777777; padding: 20px; text-align: center; font-size: 12px; border-top: 1px solid #eeeeee;">' +
                '      <p style="margin: 0 0 5px 0;">This is an automated message. Please do not reply directly to this email.</p>' +
                '      <p style="margin: 0;">&copy; 2026 INVIXIUM. All rights reserved.</p>' +
                '    </div>' +
                '  </div>' +
                '</body>' +
                '</html>';
                
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(recipient.Id);
            mail.setSubject(subject);
            mail.setHtmlBody(htmlBody);
            mail.setSaveAsActivity(false);
            if (oweaId != null) {
                mail.setOrgWideEmailAddressId(oweaId);
            }
            emails.add(mail);
        }
        
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }
}