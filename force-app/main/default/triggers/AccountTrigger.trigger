trigger AccountTrigger on Account (after insert, after update) {

    // Query CreatedBy.UserType for all accounts in trigger context
    Map<Id, Account> accountsWithCreatedBy = new Map<Id, Account>([
        SELECT Id, CreatedBy.UserType FROM Account WHERE Id IN :Trigger.newMap.keySet()
    ]);

    if (Trigger.isAfter && Trigger.isInsert) {

        // -------------------------------
        // Pricebook Assignment Logic
        // -------------------------------
        List<Id> accIds = new List<Id>();

        for (Account acc : Trigger.new) {
            accIds.add(acc.Id);
        }

        Boolean isRevenueCloudUser = CustomPermissionUtil.hasCustomPermission();

        if (isRevenueCloudUser) {
            PricebookAssignmentHandler.assignPricebooks(accIds);
        }

        // -------------------------------
        // Portal Notification Logic
        // -------------------------------
        List<Portal_Notification__c> newNotifs = new List<Portal_Notification__c>();
        Set<Id> partnerAccountIds = new Set<Id>();
        Set<Id> userIdsToNotify = new Set<Id>();

        for (Account acc : Trigger.new) {
            if (acc.ParentId != null) {
                partnerAccountIds.add(acc.ParentId);
            }
            userIdsToNotify.add(acc.CreatedById);
        }

        if (!partnerAccountIds.isEmpty()) {
            for (User u : [
                SELECT Id
                FROM User
                WHERE AccountId IN :partnerAccountIds
                AND IsActive = true
            ]) {
                userIdsToNotify.add(u.Id);
            }
        }

        for (Account acc : Trigger.new) {
            Account queriedAcc = accountsWithCreatedBy.get(acc.Id);
            // Send email alerts and notifications only if the Account was created by a Partner User (PowerPartner)
            if (queriedAcc != null && queriedAcc.CreatedBy.UserType == 'PowerPartner') {
                for (Id uId : userIdsToNotify) {
                    newNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'New Customer Created',
                        Body__c = 'Customer ' + acc.Name + ' has been successfully added to your account.',
                        Priority__c = 'Medium',
                        Type__c = 'General',
                        Target_Record_Id__c = acc.Id,
                        Is_Read__c = false
                    ));
                }
            }
        }

        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }

        // -------------------------------
        // Auto-Approval Check for Insert
        // -------------------------------
        Set<Id> approvedAccountIds = new Set<Id>();
        for (Account acc : Trigger.new) {
            if (acc.LMS_Status__c == 'Approved') {
                approvedAccountIds.add(acc.Id);
            }
        }
        if (!approvedAccountIds.isEmpty()) {
            System.enqueueJob(new LMSEndUserSyncQueueable(approvedAccountIds));
        }
    }
    
    if (Trigger.isAfter && Trigger.isUpdate) {
        LMSEndUserHandler.processApprovedAccounts(Trigger.new, Trigger.oldMap);
        
        Set<Id> partnerAccountIds = new Set<Id>();
        for (Account acc : Trigger.new) {
            if (acc.ParentId != null) {
                partnerAccountIds.add(acc.ParentId);
            }
        }
        
        Map<Id, List<Id>> partnerToUsers = new Map<Id, List<Id>>();
        if (!partnerAccountIds.isEmpty()) {
            for (User u : [
                SELECT Id, AccountId
                FROM User
                WHERE AccountId IN :partnerAccountIds
                AND IsActive = true
            ]) {
                if (!partnerToUsers.containsKey(u.AccountId)) {
                    partnerToUsers.put(u.AccountId, new List<Id>());
                }
                partnerToUsers.get(u.AccountId).add(u.Id);
            }
        }
        
        List<Portal_Notification__c> updateNotifs = new List<Portal_Notification__c>();
        for (Account acc : Trigger.new) {
            Account oldAcc = Trigger.oldMap.get(acc.Id);
            
            Set<Id> userIdsToNotify = new Set<Id>();
            userIdsToNotify.add(acc.CreatedById);
            if (acc.ParentId != null && partnerToUsers.containsKey(acc.ParentId)) {
                userIdsToNotify.addAll(partnerToUsers.get(acc.ParentId));
            }

            Account queriedAcc = accountsWithCreatedBy.get(acc.Id);
            // Send email alerts and notifications only if the Account was created by a Partner User (PowerPartner)
            Boolean isPartnerCreated = queriedAcc != null && queriedAcc.CreatedBy.UserType == 'PowerPartner';

            if (oldAcc.LMS_Status__c != 'Approved' && acc.LMS_Status__c == 'Approved' && String.isBlank(acc.LMS_End_User_Id__c) && isPartnerCreated) {
                for (Id uId : userIdsToNotify) {
                    updateNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'End User submission — approved',
                        Body__c = 'Your submission for End User ' + acc.Name + ' has been approved.',
                        Priority__c = 'Medium',
                        Type__c = 'Customer',
                        Target_Record_Id__c = acc.Id,
                        Is_Read__c = false
                    ));
                }
            }

            if (oldAcc.LMS_Status__c != 'Rejected' && acc.LMS_Status__c == 'Rejected' && isPartnerCreated) {
                String reason = acc.Rejection_Comments__c != null ? acc.Rejection_Comments__c : 'No reason provided';
                for (Id uId : userIdsToNotify) {
                    updateNotifs.add(new Portal_Notification__c(
                        User__c = uId,
                        Title__c = 'End User submission — rejected',
                        Body__c = 'Your submission for End User ' + acc.Name + ' was rejected. Reason: ' + reason,
                        Priority__c = 'High',
                        Type__c = 'Customer',
                        Target_Record_Id__c = acc.Id,
                        Is_Read__c = false
                    ));
                }
            }
        }
        
        if (!updateNotifs.isEmpty()) {
            insert updateNotifs;
        }
    }
}