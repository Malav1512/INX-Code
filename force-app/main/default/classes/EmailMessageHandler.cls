public without sharing class EmailMessageHandler {

    private static Boolean hasRun = false;

    public static void handleAfterInsert(List<EmailMessage> emails) {

        System.debug('### EmailMessageHandler.handleAfterInsert STARTs');

        if (hasRun) {
            System.debug('### Skipping execution due to recursion guard');
            return;
        }
        hasRun = true;

        try {

            List<EmailMessage> candidateEmails = new List<EmailMessage>();
            Set<Id> caseIds = new Set<Id>();

            // 1. Filter relevant incoming emails
            for (EmailMessage em : emails) {
                if (em.Incoming == true &&
                    em.ParentId != null &&
                    em.ParentId.getSObjectType() == Case.SObjectType
                ) {
                    candidateEmails.add(em);
                    caseIds.add(em.ParentId);
                }
            }

            System.debug('### Candidate Emails Count: ' + candidateEmails.size());
            System.debug('### Parent Case Ids: ' + caseIds);

            if (candidateEmails.isEmpty()) {
                System.debug('### No candidate emails found. Exiting.');
                return;
            }

            // 2. Query parent cases
            Map<Id, Case> caseMap = new Map<Id, Case>([
                SELECT Id, Status, Subject, ContactId, AccountId, OwnerId
                FROM Case
                WHERE Id IN :caseIds
            ]);

            System.debug('### Parent Cases Retrieved: ' + caseMap.keySet());

            // 3. Find existing open follow-up cases
            Map<Id, Case> existingFollowUpCases = new Map<Id, Case>();

            for (Case c : [
                SELECT Id, ParentId
                FROM Case
                WHERE ParentId IN :caseIds
                AND IsClosed = false
            ]) {
                existingFollowUpCases.put(c.ParentId, c);
            }

            System.debug('### Existing Follow-up Cases Map: ' + existingFollowUpCases);

            // 4. Supporting records
            BusinessHours bh = [
                SELECT Id
                FROM BusinessHours
                WHERE Name = 'default'
                LIMIT 1
            ];

            RecordType rt = [
                SELECT Id
                FROM RecordType
                WHERE SobjectType = 'Case'
                AND Name = 'Master'
                LIMIT 1
            ];
            group DefaultGroup =[
                SELECT id 
                FROM Group 
                WHERE DeveloperName ='DefaultGroup_560362' 
                LIMIT 1
            ];
            List<Case> casesToInsert = new List<Case>();
            Map<Id, Case> emailToNewCase = new Map<Id, Case>();

            // 5. Decision logic
            for (EmailMessage em : candidateEmails) {

                Case oldCase = caseMap.get(em.ParentId);

                if (oldCase == null) {
                    System.debug('### Old case not found for EmailMessage: ' + em.Id);
                    continue;
                }

                if (oldCase.Status == 'Closed' && !existingFollowUpCases.containsKey(oldCase.Id)) {

                    System.debug('### Creating new follow-up case for Closed Case: ' + oldCase.Id);

                    Case newCase = new Case(
                        Subject            = oldCase.Subject,
                        ContactId          = oldCase.ContactId,
                        AccountId          = oldCase.AccountId,
                        OwnerId            = DefaultGroup.ID,
                        RecordTypeId       = rt.Id,
                        BusinessHoursId    = bh.Id,
                        Origin             = 'Email',
                        Status             = 'New',
                        ParentId           = oldCase.Id,
                        SuppliedEmail      = em.FromAddress,
                        Description        = em.TextBody != null
                                             ? em.TextBody.substring(0, Math.min(32000, em.TextBody.length()))
                                             : null,
                        description__c     = em.TextBody
                    );

                    casesToInsert.add(newCase);
                    emailToNewCase.put(em.Id, newCase);

                } else if (oldCase.Status == 'Closed' && existingFollowUpCases.containsKey(oldCase.Id)) {
                    System.debug('### Reusing existing follow-up case ' +existingFollowUpCases.get(oldCase.Id).Id +' for EmailMessage: ' + em.Id);
                    emailToNewCase.put(em.Id, existingFollowUpCases.get(oldCase.Id));
                }
            }

            // 6. Insert new cases
            if (!casesToInsert.isEmpty()) {
                System.debug('### Inserting New Cases Count: ' + casesToInsert.size());
                insert casesToInsert;
            }

            // 7. Reparent emails
            List<EmailMessage> emailsToUpdate = new List<EmailMessage>();
            for (Id emailId : emailToNewCase.keySet()) {
                System.debug('checking for new case id '+emailToNewCase.get(emailId).Id);
                emailsToUpdate.add(new EmailMessage(
                    Id = emailId,
                    ParentId = emailToNewCase.get(emailId).Id
                    //RelatedToId=emailToNewCase.get(emailId).Id
                ));
            }

            if (!emailsToUpdate.isEmpty()) {
                System.debug('### Reparenting Emails Count: ' + emailsToUpdate.size());
                update emailsToUpdate;
            }

            System.debug('### EmailMessageHandler.handleAfterInsert SUCCESS');

        } catch (Exception e) {

            System.debug('### ERROR in EmailMessageHandler.handleAfterInsert');
            System.debug('### Error Message: ' + e.getMessage());
            System.debug('### Stack Trace: ' + e.getStackTraceString());
            
        }
    }
}