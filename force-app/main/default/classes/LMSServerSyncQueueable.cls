public class LMSServerSyncQueueable
implements Queueable, Database.AllowsCallouts {

    private Set<Id> serverIds;
    private Boolean isManualApproval;

    public LMSServerSyncQueueable(Set<Id> serverIds) {
        this.serverIds = serverIds;
        this.isManualApproval = false; // default: no toast
    }

    public LMSServerSyncQueueable(Set<Id> serverIds, Boolean isManualApproval) {
        this.serverIds = serverIds;
        this.isManualApproval = isManualApproval;
    }

    public void execute(QueueableContext context) {
        List<Server__c> servers = [
            SELECT Id,
                   Name,
                   CreatedBy.Email,
                   CreatedBy.UserType,
                   Account__c
            FROM Server__c
            WHERE Id IN :serverIds
        ];

        for (Server__c srv : servers) {
            LMSServerApi.createServer(srv.Id, isManualApproval);
        }
    }
}