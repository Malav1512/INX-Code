/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 03-24-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public class IPQApprovalSubmissionQueueable implements Queueable {

    private final Id quoteId;

    public IPQApprovalSubmissionQueueable(Id quoteId) {
        this.quoteId = quoteId;
    }

    public void execute(QueueableContext context) {
        try {
            Quote q = [
                SELECT Id, IPQ_Sub_Stage__c, IPQ_Approval_Submitted__c 
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1
            ];

            // Safety checks
            if (q.IPQ_Approval_Submitted__c == true) return;
            if (q.IPQ_Sub_Stage__c != 'IPQ Submitted') return;

            // Check if already pending (very rare, but safe)
            ProcessInstance[] pending = [
                SELECT Id FROM ProcessInstance 
                WHERE TargetObjectId = :q.Id AND Status = 'Pending' LIMIT 1
            ];
            if (!pending.isEmpty()) return;

            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(q.Id);
            req.setComments('Auto-submitted for IPQ approval after clone/creation');
            // req.setProcessDefinitionNameOrId('IPQ_Approval_Process');   // ← uncomment if needed

            Approval.ProcessResult result = Approval.process(req);

            if (result.isSuccess()) {
                // Optional: mark as submitted (if you use this field elsewhere)
                q.IPQ_Approval_Submitted__c = true;
                //q.IPQ_Sub_Stage__c = 'IPQ Submitted';     // now clean value
                update q;
            } else if (!result.getErrors().isEmpty()) {
                // Very limited logging – consider Platform Event or custom object log
                System.debug(LoggingLevel.ERROR, 'Approval submission failed for ' + q.Id + ' → ' + result.getErrors()[0].getMessage());
            }

        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Queueable approval failed for Quote ' + quoteId + '\n' + e.getMessage() + '\n' + e.getStackTraceString());
            // Optionally publish Platform Event here for monitoring
        }
    }
}