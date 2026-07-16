public class LMSEndUserRejectedQueueable
implements Queueable {

    private Set<Id> accountIds;

    public LMSEndUserRejectedQueueable(
        Set<Id> accountIds
    ){
        this.accountIds = accountIds;
    }

    public void execute( QueueableContext context){

        List<Account> accounts = [
            SELECT Id,
                   Name,
                   Rejection_Comments__c,
                   CreatedById,
                   CreatedBy.Email,
                   CreatedBy.AccountId,Type
            FROM Account
            WHERE Id IN :accountIds
        ];

        List<Account> accountsToDelete = new List<Account>();

        for(Account acc : accounts){

            if(
                acc.Type == 'End User'
            ){
                List<Id> recipients = new List<Id>();
                // Partner User
                recipients.add(acc.CreatedById);
                if (acc.CreatedBy.AccountId != null) {
                    for (User u : [
                        SELECT Id 
                        FROM User 
                        WHERE AccountId = :acc.CreatedBy.AccountId 
                        AND IsActive = true
                    ]) {
                        if (u.Id != acc.CreatedById) {
                            recipients.add(u.Id);
                        }
                    }
                }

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
        }
    }
}