public class LMSEndUserSyncQueueable
implements Queueable, Database.AllowsCallouts {

    private Set<Id> accountIds;
    private Boolean isManualApproval;

    public LMSEndUserSyncQueueable(Set<Id> accountIds) {
        this.accountIds = accountIds;
        this.isManualApproval = false; // default: no toast
    }

    public LMSEndUserSyncQueueable(Set<Id> accountIds, Boolean isManualApproval) {
        this.accountIds = accountIds;
        this.isManualApproval = isManualApproval;
    }

    public void execute(QueueableContext context) {
        List<Account> accounts = [SELECT Id, Name, CreatedBy.Email, CreatedBy.UserType FROM Account WHERE Id IN :accountIds];
        for (Account acc : accounts) {
            System.debug('Syncing Account to LMS: ' + acc.Name);
            LMSEndUserAPIService.createEndUser(acc.Id, isManualApproval);
        }
    }
}