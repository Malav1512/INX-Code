/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : AutoResponseQueueable
 * Author          : khumansingh 
 * Created Date    : Mar 1, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Mar 1, 2026
 * Description     : this class is being called from trigger just to test the scenerio where the auto response is not being threaded clearly in the gmail to 
  to create artificial delay in the auto response email from our end we are using queable  
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Mar 1, 2026  │ Khuman singh   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class AutoResponseQueueable implements Queueable {

    private Set<Id> caseIds;

    public AutoResponseQueueable(Set<Id> caseIds){
        this.caseIds = caseIds;
    }

    public static void enqueue(Set<Id> caseIds){
        System.enqueueJob(new AutoResponseQueueable(caseIds));
    }

    public void execute(QueueableContext context){

        List<Case> cases = [
            SELECT Id, ContactId, SuppliedEmail, SuppliedName, ParentId
            FROM Case
            WHERE Id IN :caseIds
        ];

        CaseTriggerHandler.sendAutoResponse(cases);
    }
}