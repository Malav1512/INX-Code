trigger ServerTrigger on Server__c (after insert, after update) {
    if (LMSEndUserHandler.isSyncing) {
        return;
    }
   
    List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
    List<Partner_Enduser_Relationship__c> partnerRelationships = new List<Partner_Enduser_Relationship__c>();
    Set<Id> accountIds = new Set<Id>();
    Set<Id> userIdsToNotify = new Set<Id>();
    
    for (Server__c s : Trigger.new) {
        if (s.Account__c != null) {
            accountIds.add(s.Account__c);
        }
        userIdsToNotify.add(s.CreatedById);
    }
    
    Map<Id, Account> accMap = new Map<Id, Account>();
    if (!accountIds.isEmpty()) {
        partnerRelationships = [
            SELECT Id, LMS_End_User_Id__c, End_User_Account__c
            FROM Partner_Enduser_Relationship__c
            WHERE End_User_Account__c IN :accountIds 
            AND LMS_End_User_Id__c != null
        ];
        
        accMap = new Map<Id, Account>([
            SELECT Id, ParentId FROM Account WHERE Id IN :accountIds
        ]);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Account a : accMap.values()) {
            if (a.ParentId != null) {
                partnerAccountIds.add(a.ParentId);
            } else {
                partnerAccountIds.add(a.Id);
            }
        }
        
        for (User u : [SELECT Id FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
            userIdsToNotify.add(u.Id);
        }
    }
    
    if (Trigger.isAfter && Trigger.isInsert) {
        for (Server__c s : Trigger.new) {
            for (Id uId : userIdsToNotify) {
                newNotifs.add(new Portal_Notification__c(
                    User__c = uId,
                    Title__c = 'New Server Registered',
                    Body__c = 'Server ' + s.Name + ' has been registered successfully.',
                    Priority__c = 'Medium',
                    Type__c = 'Server',
                    Target_Record_Id__c = s.Id,
                    Is_Read__c = false
                ));
            }
        }
        
        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }

        // Send email to Technical_Service_Team public group when a server is added (status is Pending Review)
        List<Id> adminGroupUsers = LMSEmailService.getPublicGroupUsers('Technical_Service_Team');
        if (!adminGroupUsers.isEmpty()) {
            for (Server__c s : Trigger.new) {
                if (s.LMS_Status__c == 'Pending Review') {
                    LMSEmailService.sendEmailUsingTemplate(
                        'LMS_Server_Approve_Reject_Template',
                        adminGroupUsers,
                        s.Id
                    );
                }
            }
        }

        // -------------------------------
        // Auto-Approval Check for Insert
        // -------------------------------
        Set<Id> approvedServerIds = new Set<Id>();
        for (Server__c s : Trigger.new) {
            if (s.LMS_Status__c == 'Approved') {
                approvedServerIds.add(s.Id);
            }
        }
        if (!approvedServerIds.isEmpty()) {
            System.enqueueJob(new LMSServerSyncQueueable(approvedServerIds));
        }
    }
    
    if (Trigger.isAfter && Trigger.isUpdate) {
        // Query active users of the partner accounts
        Map<Id, List<Id>> partnerToUsers = new Map<Id, List<Id>>();
        if (!accountIds.isEmpty()) {
            Set<Id> partnerAccountIds = new Set<Id>();
            for (Account a : accMap.values()) {
                if (a.ParentId != null) {
                    partnerAccountIds.add(a.ParentId);
                } else {
                    partnerAccountIds.add(a.Id);
                }
            }
            
            if (!partnerAccountIds.isEmpty()) {
                for (User u : [SELECT Id, AccountId FROM User WHERE AccountId IN :partnerAccountIds AND IsActive = true]) {
                    if (!partnerToUsers.containsKey(u.AccountId)) {
                        partnerToUsers.put(u.AccountId, new List<Id>());
                    }
                    partnerToUsers.get(u.AccountId).add(u.Id);
                }
            }
        }

        List<Portal_Notification__c> updateNotifs = new List<Portal_Notification__c>();
        for (Server__c s : Trigger.new) {
            Server__c oldS = Trigger.oldMap.get(s.Id);
            
            Set<Id> userIdsToNotifyUpdate = new Set<Id>();
            userIdsToNotifyUpdate.add(s.CreatedById);
            if (s.Account__c != null && accMap.containsKey(s.Account__c)) {
                Account a = accMap.get(s.Account__c);
                Id partnerAccId = a.ParentId != null ? a.ParentId : a.Id;
                if (partnerAccId != null && partnerToUsers.containsKey(partnerAccId)) {
                    userIdsToNotifyUpdate.addAll(partnerToUsers.get(partnerAccId));
                }
            }
            
            if (oldS.LMS_Status__c != 'Approved' && s.LMS_Status__c == 'Approved' && s.ServerId__c == null) {
                for (Id uId : userIdsToNotifyUpdate) {
                    updateNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'Server submission — approved',
                        Body__c = 'Your submission for Server ' + s.Name + ' has been approved.',
                        Priority__c = 'Medium',
                        Type__c = 'Server',
                        Target_Record_Id__c = s.Id,
                        Is_Read__c = false
                    ));
                }
            }
            
            if (oldS.LMS_Status__c != 'Rejected' && s.LMS_Status__c == 'Rejected') {
                String reason = s.Rejection_Comments__c != null ? s.Rejection_Comments__c : 'No reason provided';
                for (Id uId : userIdsToNotifyUpdate) {
                    updateNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'Server submission — rejected',
                        Body__c = 'Your submission for Server ' + s.Name + ' was rejected. Reason: ' + reason,
                        Priority__c = 'High',
                        Type__c = 'Server',
                        Target_Record_Id__c = s.Id,
                        Is_Read__c = false
                    ));
                }
            }
        }
        
        if (!updateNotifs.isEmpty()) {
            insert updateNotifs;
        }

        LMSCreateServerHandler.processApprovedServers(
            Trigger.new,
            Trigger.oldMap
        );
    }
}