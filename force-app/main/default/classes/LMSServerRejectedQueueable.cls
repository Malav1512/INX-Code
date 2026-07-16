public class LMSServerRejectedQueueable
implements Queueable {

    private Set<Id> serverIds;

    public LMSServerRejectedQueueable(
        Set<Id> serverIds
    ){
        this.serverIds = serverIds;
    }

    public void execute( QueueableContext context){

        List<Server__c> servers = [
            SELECT Id,
                   Name,
                   Rejection_Comments__c,
                   CreatedById,
                   CreatedBy.Email,
                   CreatedBy.UserType,
                   CreatedBy.AccountId,
                   Account__c
            FROM Server__c
            WHERE Id IN :serverIds
        ];

        List<Server__c> serversToDelete = new List<Server__c>();

        for(Server__c srv : servers){

             if(srv.CreatedBy.UserType == 'PowerPartner'){
                List<Id> recipients = new List<Id>();
                // Partner User
                recipients.add(srv.CreatedById);
                if (srv.CreatedBy.AccountId != null) {
                    for (User u : [
                        SELECT Id 
                        FROM User 
                        WHERE AccountId = :srv.CreatedBy.AccountId 
                        AND IsActive = true
                    ]) {
                        if (u.Id != srv.CreatedById) {
                            recipients.add(u.Id);
                        }
                    }
                }

                LMSEmailService.sendEmailUsingTemplate(
                    'LMS_Server_Approve_Reject_Template',
                    recipients,
                    srv.Id
                );

                serversToDelete.add(srv);
            }
        }

        if(!serversToDelete.isEmpty()){
            delete serversToDelete;
        }
    }
}