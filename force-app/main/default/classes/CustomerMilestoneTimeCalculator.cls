global class CustomerMilestoneTimeCalculator  implements Support.MilestoneTriggerTimeCalculator  {
    global Integer calculateMilestoneTriggerTime(String caseId, String milestoneTypeId){
        Case c = [SELECT Priority, Id, Account.BillingCountry FROM Case WHERE Id=:caseId];
        MilestoneType mt = [SELECT Name FROM MilestoneType WHERE Id=:milestoneTypeId];
        System.debug('Case Priority: ' + c.Priority);
        Integer milestoneTime = 0;
        String priority = '2';// for high priority 7, 8, 9, 10.
        if(c.Priority == '4' || c.Priority == '5' || c.Priority == '6'){
            priority = '3'; // for medium priority 7, 8, 9, 10.
        }else if(c.Priority == '1' || c.Priority == '2' || c.Priority == '3'){
            priority = '4'; // for low priority 1, 2, 3.
        }

        String metadataName = c.Account.BillingCountry.replaceAll(' ', '_') + '_' + mt.Name + '_P' + priority;
        Milestone_Time_Manager__mdt mtm = Milestone_Time_Manager__mdt.getInstance(metadataName);
        if(mtm != null){
            milestoneTime = Integer.valueOf(mtm.Milestone_Minutes__c);
        }else{
            metadataName = 'Other_' + mt.Name + '_P' + priority;
            mtm = Milestone_Time_Manager__mdt.getInstance(metadataName);    
            milestoneTime = mtm != null ? Integer.valueOf(mtm.Milestone_Minutes__c) : 0;
        }
        return milestoneTime;
    }
}