/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 03-24-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public without sharing class IPQProcessHandler {

    @AuraEnabled
    public static void processBypass(Id quoteId) {

        Quote q = [SELECT Id, Status, IPQ_Sub_Stage__c, OwnerId,
                IPQ_Engineering_Owner__c,
                Technical_sales_Owner__c,
                (SELECT Id, Total_Efforts__c FROM Customization_Line_Items__r) 
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1];

        if (q.Customization_Line_Items__r.isEmpty()) {
            throw new AuraHandledException('Validation Failed: Customization Line Items are missing.');
        }

        for (Customization_Line_Item__c item : q.Customization_Line_Items__r) {
            if (item.Total_Efforts__c == null || item.Total_Efforts__c <= 0) {
                throw new AuraHandledException('Validation Failed: Total Efforts must be filled.');
            }
        }

        q.IPQ_Sub_Stage__c = 'Executive Review';
        q.IPQ_Track_Date__c = Date.today();

        update q;

        handleCEONotification(q);
    }

    private static void handleCEONotification(Quote q) {

        // ---------------------------------------------------
        // 1. Get all users from groups
        // ---------------------------------------------------
        Set<String> groupNames = new Set<String>{
            'Engineering_Team',
            'Technical_Sales_User',
            'Executive_Review'
        };

        Set<Id> allUsers = getUsersFromGroups(groupNames);

        // ---------------------------------------------------
        // 2. Get ONLY Executive Review users (for Task)
        // ---------------------------------------------------
        Set<Id> execUsers = getUsersFromGroups(new Set<String>{'Executive_Review'});

        // ---------------------------------------------------
        // 3. TASK → Executive Review only
        // ---------------------------------------------------
        List<Task> tasks = new List<Task>();

        for (Id userId : execUsers) {
            tasks.add(new Task(
                Subject = 'Customization Costing',
                OwnerId = userId,
                WhatId = q.Id,
                Priority = 'High',
                Description = 'This request has bypassed standard Engineering estimation.',
                Status = 'Not Started',
                ActivityDate = Date.today().addDays(2)
            ));
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }

        // ---------------------------------------------------
        // 4. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Expedited_Template' 
            LIMIT 1
        ];

        // ---------------------------------------------------
        // 5. EMAIL → ALL GROUP USERS
        // ---------------------------------------------------
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        for (Id userId : allUsers) {
            mails.add(createMail(userId, q.Id, et.Id));
        }

        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
    }


    @AuraEnabled
    public static void handleRejection(Id quoteId, String comment) {

        Quote q = [
            SELECT Id, IPQ_Sub_Stage__c, OwnerId,
                Requested_By__c,
                Technical_Sales_Owner__c
            FROM Quote 
            WHERE Id = :quoteId 
            LIMIT 1
        ];
        
        if (q.IPQ_Sub_Stage__c == 'IPQ Submitted' || 
            q.IPQ_Sub_Stage__c == 'Scoping & Discovery' || 
            q.IPQ_Sub_Stage__c == 'Executive Review') { 
            
            q.IPQ_Sub_Stage__c = 'IPQ Rejected';
            q.IPQ_Rejection_Comment__c = comment;
            q.IPQ_Track_Date__c = Date.today();

        } else {
            throw new AuraHandledException('Rejection Denied: This Quote has already cleared the Scoping stage.');
        }
        
        update q;

        sendRejectionEmails(q);
    }

    private static void sendRejectionEmails(Quote q) {

        // ---------------------------------------------------
        // 1. Fetch CEO
        // ---------------------------------------------------
        /*List<User> ceoList = [
            SELECT Id 
            FROM User 
            WHERE UserRole.DeveloperName = 'CEO' 
            AND IsActive = true 
            LIMIT 1
        ];*/
        List<User> ceoList = [SELECT Id 
                FROM User 
                WHERE IsActive = true 
                  AND Id IN (
                    SELECT AssigneeId 
                    FROM PermissionSetAssignment 
                    WHERE PermissionSet.Label = 'Management'
                  ) 
                LIMIT 1];

        Id ceoId = ceoList.isEmpty() ? null : ceoList[0].Id;

        // ---------------------------------------------------
        // 2. Collect Recipients
        // ---------------------------------------------------
        Set<Id> recipientIds = new Set<Id>();

        recipientIds.add(q.Requested_By__c);
        recipientIds.add(q.Technical_Sales_Owner__c);
        recipientIds.add(ceoId);

        // ---------------------------------------------------
        // 3. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Rejected_Template'
            LIMIT 1
        ];

        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        // ---------------------------------------------------
        // 4. Create Emails
        // ---------------------------------------------------
        for (Id userId : recipientIds) {
            if (userId != null) {
                mails.add(createMail(userId, q.Id, et.Id));
            }
        }

        // ---------------------------------------------------
        // 5. Send Emails
        // ---------------------------------------------------
        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
    }

    private static Set<Id> getAllRecipients(Quote q){
        Set<Id> recipientIds = new Set<Id>();
        for (PermissionSetAssignment psa : [SELECT AssigneeId FROM PermissionSetAssignment WHERE PermissionSet.Name = 'Technical_Sales_user' AND Assignee.IsActive = true]) {
            recipientIds.add(psa.AssigneeId);
        }

       /* User ceo = [SELECT Id, Email, UserRole.DeveloperName 
            FROM User 
            WHERE UserRole.DeveloperName = 'CEO' 
            AND IsActive = true 
            LIMIT 1];*/
       	User ceo = [SELECT Id 
                FROM User 
                WHERE IsActive = true 
                  AND Id IN (
                    SELECT AssigneeId 
                    FROM PermissionSetAssignment 
                    WHERE PermissionSet.Label = 'Management'
                  ) 
                LIMIT 1];

        recipientIds.add(ceo.Id);
        if (q.OwnerId != null) recipientIds.add(q.OwnerId);
        return recipientIds;
    }

    @AuraEnabled
    public static void handleSendToEng(Id quoteId, Id selectedOwnerId) {

        Quote q = [SELECT Id, Status, IPQ_Sub_Stage__c, Name, OwnerId,
                IPQ_Engineering_Owner__c,
                Technical_sales_Owner__c,
                (SELECT Id FROM Customization_Line_Items__r) 
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1];

        if (q.Customization_Line_Items__r.isEmpty()) {
            throw new AuraHandledException('Error: You cannot send to Engineering without at least one Customization Line Item.');
        }
        
        if (q.IPQ_Sub_Stage__c == 'Scoping & Discovery') { 
            q.IPQ_Sub_Stage__c = 'Engineering Estimation';
            q.IPQ_Engineering_Owner__c = selectedOwnerId;
            q.IPQ_Track_Date__c = Date.today();
        } else {
            throw new AuraHandledException('This Quote is not at Scoping & Discovery stage.');
        }
        
        update q;

        SendToEngEmails(q);
    }


    private static void SendToEngEmails(Quote q) {

        List<Task> engineeringTasks = new List<Task>();
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Engineering_Estimation_Template' 
            LIMIT 1
        ];

        // ---------------------------------------------------
        // 1. Get Users from Groups (Reusable Method)
        // ---------------------------------------------------
        Set<Id> engUserIds = getUsersFromGroups(
            new Set<String>{'Engineering_Team'}
        );

        Set<Id> techUserIds = getUsersFromGroups(
            new Set<String>{'Technical_Sales_User'}
        );

        // ---------------------------------------------------
        // 2. TASK → ONLY Engineering Owner (UPDATED)
        // ---------------------------------------------------
        if (q.IPQ_Engineering_Owner__c != null) {
            engineeringTasks.add(new Task(
                Subject = 'Engineering Estimation',
                OwnerId = q.IPQ_Engineering_Owner__c,
                WhatId = q.Id,
                Priority = 'Normal',
                Status = 'Not Started',
                Description = 'Please fill customization Line Items.',
                ActivityDate = Date.today().addDays(2)
            ));
        }

        // ---------------------------------------------------
        // 3. EMAIL → Engineering + Technical (no duplicates)
        // ---------------------------------------------------
        Set<Id> allRecipients = new Set<Id>();
        allRecipients.addAll(engUserIds);
        allRecipients.addAll(techUserIds);
        

        for (Id userId : allRecipients) {
            mails.add(createMail(userId, q.Id, et.Id));
        }

        // ---------------------------------------------------
        // 4. EXECUTION
        // ---------------------------------------------------
        if (!engineeringTasks.isEmpty()) {
            insert engineeringTasks;
        }

        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
    }

    private static void sendBellNotification(Set<String> recipients, Id targetId, String quoteName) {
        CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType 
                                                   WHERE DeveloperName = 'IPQ_Engineering_Notification' LIMIT 1];
        
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('New Engineering Request');
        notification.setBody('A new IPQ (' + quoteName + ') has been assigned for effort estimation.');
        notification.setNotificationTypeId(notificationType.Id);
        notification.setTargetId(targetId);
        
        if(!recipients.isEmpty()) {
            notification.send(recipients);
        }
    }

    private static Messaging.SingleEmailMessage createMail(Id userId, Id quoteId, Id templateId) {
        User u = [SELECT Email FROM User WHERE Id = :userId LIMIT 1];
        Contact dummyContact = [SELECT Id FROM Contact LIMIT 1];
        
        OrgWideEmailAddress owea = [
            SELECT Id 
            FROM OrgWideEmailAddress 
            WHERE Address = 'order@invixium.com' 
            LIMIT 1
        ];

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setTargetObjectId(dummyContact.Id); 
        mail.setWhatId(quoteId);
        mail.setTreatTargetObjectAsRecipient(false);   
        mail.setToAddresses(new String[] { u.Email });
        mail.setTemplateId(templateId);
        mail.setOrgWideEmailAddressId(owea.Id);
        mail.setSaveAsActivity(false); 
        return mail;
    }

    
  
    @AuraEnabled
    public static void handleSubmitToCEO(Id quoteId, String engineeringComment) {
        System.debug('From LWC engineering Team Comment' +engineeringComment);

        // ---------------------------------------------------
        // 1. Fetch Quote
        // ---------------------------------------------------
        Quote q = [
            SELECT Id, Name, IPQ_Sub_Stage__c,Engineering_Team_Comment__c
            FROM Quote 
            WHERE Id = :quoteId 
            LIMIT 1
        ];
        System.debug('Engineering Team Comment' +q.Engineering_Team_Comment__c);

        // ---------------------------------------------------
        // 2. Update Stage
        // ---------------------------------------------------
        if (q.IPQ_Sub_Stage__c == 'Engineering Estimation') {
            q.IPQ_Sub_Stage__c = 'Executive Review';
            q.IPQ_Track_Date__c = Date.today();
            q.Back_to_Engineering__c = false;
            // STORE COMMENT HERE
            if (String.isNotBlank(engineeringComment)) {
                q.Engineering_Team_Comment__c = engineeringComment;
            }
            update q;
        } else {
            throw new AuraHandledException('Error: IPQ is not at Engineering Estimation stage.');
        }

        // ---------------------------------------------------
        // 3. Get Users from Groups
        // ---------------------------------------------------
        Set<String> allGroups = new Set<String>{
            'Engineering_Team',
            'Technical_Sales_User',
            'Executive_Review'
        };

        Set<String> execGroup = new Set<String>{
            'Executive_Review'
        };

        Set<Id> allUsers = getUsersFromGroups(allGroups);
        Set<Id> execUsers = getUsersFromGroups(execGroup);

        // ---------------------------------------------------
        // 4. TASK → ONLY Executive Review
        // ---------------------------------------------------
        List<Task> tasks = new List<Task>();

        for (Id userId : execUsers) {
            tasks.add(new Task(
                Subject = 'Customization Costing',
                OwnerId = userId,
                WhatId = q.Id,
                Priority = 'High',
                Status = 'Not Started',
                Description = 'Provide Pricing Input.',
                ActivityDate = Date.today().addDays(2)
            ));
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }

        // ---------------------------------------------------
        // 5. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Engineering_to_CEO_Template' 
            LIMIT 1
        ];

        // ---------------------------------------------------
        // 6. EMAIL → ALL GROUP USERS
        // ---------------------------------------------------
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        for (Id userId : allUsers) {
            mails.add(createMail(userId, q.Id, et.Id));
        }

        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
        // Post to Chatter
        if (String.isNotBlank(engineeringComment)) {
            FeedItem fi = new FeedItem(
                ParentId = quoteId,
                Body = 'Engineering Submission to CEO:\n\n' + engineeringComment
            );
            insert fi;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getEngineeringUsers() {
        return [SELECT Id, Name FROM User 
                WHERE Id IN (SELECT UserOrGroupId FROM GroupMember 
                             WHERE Group.DeveloperName = 'Engineering_Team')
                AND IsActive = true];
    }

    public static Set<Id> getUsersFromGroups(Set<String> groupDevNames) {

        Set<Id> userIds = new Set<Id>();

        for (GroupMember gm : [
            SELECT UserOrGroupId, Group.DeveloperName
            FROM GroupMember
            WHERE Group.DeveloperName IN :groupDevNames
        ]) {
            if (String.valueOf(gm.UserOrGroupId).startsWith('005')) {
                userIds.add(gm.UserOrGroupId);
            }
        }

        return userIds;
    }
}