public class LMSEndUserSyncQueueable
implements Queueable, Database.AllowsCallouts {

    private Set<Id> accountIds;

    public LMSEndUserSyncQueueable(
        Set<Id> accountIds
    ){
        this.accountIds = accountIds;
    }

    public void execute(
        QueueableContext context
    ){

        List<Account> accounts = [
            SELECT Id,
                   Name,
                   CreatedBy.Email,
                   CreatedBy.UserType
            FROM Account
            WHERE Id IN :accountIds
        ];

        for(Account acc : accounts){

            if(acc.CreatedBy.UserType == 'PowerPartner'){

                System.debug(
                    'Partner Account Found: ' +
                    acc.Name
                );
                LMSEndUserAPIService.createEndUser(acc.Id);
            }
        }
    }
}