trigger AccountTrigger on Account (after insert,after update) {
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

        if (!newNotifs.isEmpty()) {
            insert newNotifs;
        }
    }
    if (Trigger.isAfter && Trigger.isUpdate) {
        LMSEndUserHandler.processApprovedAccounts(Trigger.new,Trigger.oldMap);
        
        List<Portal_Notification__c> updateNotifs = new List<Portal_Notification__c>();
        for (Account acc : Trigger.new) {
            Account oldAcc = Trigger.oldMap.get(acc.Id);

            if (oldAcc.LMS_Status__c != 'Approved' && acc.LMS_Status__c == 'Approved') {
                updateNotifs.add(new Portal_Notification__c(
                    User__c = acc.CreatedById,
                    Title__c = 'End User submission — approved',
                    Body__c = 'Your submission for End User ' + acc.Name + ' has been approved.',
                    Priority__c = 'Medium',
                    Type__c = 'Customer',
                    Target_Record_Id__c = acc.Id,
                    Is_Read__c = false
                ));
            }

            if (oldAcc.LMS_Status__c != 'Rejected' && acc.LMS_Status__c == 'Rejected') {
                String reason = acc.Rejection_Comments__c != null ? acc.Rejection_Comments__c : 'No reason provided';
                updateNotifs.add(new Portal_Notification__c(
                    User__c = acc.CreatedById,
                    Title__c = 'End User submission — rejected',
                    Body__c = 'Your submission for End User ' + acc.Name + ' was rejected. Reason: ' + reason,
                    Priority__c = 'High',
                    Type__c = 'Customer',
                    Target_Record_Id__c = acc.Id,
                    Is_Read__c = false
                ));
            }
        }
        
        if (!updateNotifs.isEmpty()) {
            insert updateNotifs;
        }
    }
}