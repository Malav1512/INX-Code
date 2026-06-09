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
                   CreatedBy.Email,
                   CreatedBy.UserType
            FROM Account
            WHERE Id IN :accountIds
        ];

        List<Account> accountsToDelete = new List<Account>();

        for(Account acc : accounts){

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
        }
    }
}