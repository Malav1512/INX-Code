trigger AssetLineItemTrigger on Asset_Line_Item__c (after insert, after update, after delete, after undelete) {
    Set<Id> accountIds = new Set<Id>();
    if (Trigger.isInsert || Trigger.isUpdate || Trigger.isUndelete) {
        for (Asset_Line_Item__c ali : Trigger.new) {
            if (ali.End_User_Account__c != null) {
                accountIds.add(ali.End_User_Account__c);
            }
            if (Trigger.isUpdate) {
                Asset_Line_Item__c oldAli = Trigger.oldMap.get(ali.Id);
                if (oldAli.End_User_Account__c != null && oldAli.End_User_Account__c != ali.End_User_Account__c) {
                    accountIds.add(oldAli.End_User_Account__c);
                }
            }
        }
    }
    if (Trigger.isDelete) {
        for (Asset_Line_Item__c ali : Trigger.old) {
            if (ali.End_User_Account__c != null) {
                accountIds.add(ali.End_User_Account__c);
            }
        }
    }
    
    if (!accountIds.isEmpty()) {
        LMSEndUserHandler.enqueueSyncForAccounts(accountIds);
    }
}