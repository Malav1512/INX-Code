public class LMSServerSyncQueueable
implements Queueable, Database.AllowsCallouts {

    private Set<Id> serverIds;

    public LMSServerSyncQueueable(
        Set<Id> serverIds
    ){
        this.serverIds = serverIds;
    }

    public void execute(
        QueueableContext context
    ){

        List<Server__c> servers = [
            SELECT Id,
                   Name,
                   CreatedBy.Email,
                   CreatedBy.UserType,
                   Account__c
            FROM Server__c
            WHERE Id IN :serverIds
        ];

        for(Server__c acc : servers){

         /*   if(acc.CreatedBy.UserType == 'PowerPartner'){

                System.debug(
                    'Partner Account Found: ' +
                    acc.Name
                );
                
            }*/
            LMSServerApi.createServer(acc.Account__c);
        }
    }
}