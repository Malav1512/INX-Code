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
                   CreatedBy.Email,
                   CreatedBy.UserType,
                   Account__c
            FROM Server__c
            WHERE Id IN :serverIds
        ];


        List<Server__c> serversToDelete = new List<Server__c>();

    /*    for(Server__c acc : servers){

             if(
                acc.CreatedBy.UserType == 'PowerPartner'
            ){
                List<Id> recipients = new List<Id>();
                // Partner User
                recipients.add(acc.CreatedById);
                // Technical Service Team Public Group
                recipients.addAll(
                    LMSEmailService.getPublicGroupUsers(
                        'Technical_Service_Team'
                    )
                );  

                LMSEmailService.sendEmailUsingTemplate(
                    'LMS_End_User_Approve_Reject_Template',
                    recipients,
                    acc.Id
                );

                accountsToDelete.add(acc);
            }
            
        }

        if(!accountsToDelete.isEmpty()){
            delete accountsToDelete;
        }*/
}
}