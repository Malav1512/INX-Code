public class QuoteIPQEscalationScheduler implements Schedulable {

    public void execute(SchedulableContext sc) {
        System.debug('QuoteIPQEscalationScheduler.execute() started');
        processEscalations(null);
    }

    public static void processEscalations(String quoteId) {
        System.debug('processEscalations() called with quoteId: ' + quoteId);

        List<Quote> quoteList;
        Date thresholdDate = getBusinessDaysBack(Date.today(), 2);
        System.debug('Threshold Date: ' + thresholdDate);

        if (quoteId != null) {
            quoteList = [
                SELECT Id, Name, OwnerId, Status, IPQ_Track_Date__c,
                    IPQ_Sub_Stage__c, Technical_Sales_Owner__c, Requested_By__c
                FROM Quote
                WHERE Id = :quoteId And IPQ_Track_Date__c <= :thresholdDate
            ];
            System.debug('Query with specific quoteId returned: ' + quoteList.size() + ' records');
        } else {
            quoteList = [
                SELECT Id, Name, OwnerId, Status, IPQ_Track_Date__c,
                    IPQ_Sub_Stage__c, Technical_Sales_Owner__c, Requested_By__c
                FROM Quote
                WHERE IPQ_Track_Date__c <= :thresholdDate
            ];
            System.debug('Query without quoteId returned: ' + quoteList.size() + ' records');
        }

        if (quoteList.isEmpty()) {
            System.debug('No quotes found. Exiting.');
            return;
        }

        Id templateId = getEmailTemplateId();
        System.debug('Email Template ID: ' + templateId);

        Id ceoId = getCEOUserId();
        System.debug('CEO User ID: ' + ceoId);

        List<Messaging.SingleEmailMessage> emails = buildEmails(quoteList, templateId, ceoId);
        System.debug('Emails built: ' + emails.size());

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
            System.debug('Emails sent successfully');
        } else {
            System.debug('No emails to send for Quote IPQ Escalation.');
        }
    }

    private static List<Messaging.SingleEmailMessage> buildEmails(
        List<Quote> quoteList, Id templateId, Id ceoId
    ) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Quote q : quoteList) {
            System.debug('Processing Quote: ' + q.Id + ' | Stage: ' + q.IPQ_Sub_Stage__c);

            if (isIgnoredStage(q.IPQ_Sub_Stage__c)) {
                System.debug('Quote ' + q.Id + ' in ignored stage, skipping');
                continue;
            }

            if (isCEOStage(q.IPQ_Sub_Stage__c)) {
                System.debug('Adding email for CEO: ' + ceoId);
                emails.add(CustomizationLineItemController.createMail(ceoId, q.Id, templateId));
            }
            else if (q.IPQ_Sub_Stage__c == 'Engineering Estimation') {
                Set<Id> engUsers = IPQProcessHandler.getUsersFromGroups(
                    new Set<String>{'Engineering_Team'}
                );
                System.debug('Engineering users found: ' + engUsers.size());

                for (Id userId : engUsers) {
                    emails.add(CustomizationLineItemController.createMail(userId, q.Id, templateId));
                }
            }
            else if (isTechSalesStage(q.IPQ_Sub_Stage__c)) {
                if (q.Technical_Sales_Owner__c != null) {
                    System.debug('Adding email for Tech Sales Owner: ' + q.Technical_Sales_Owner__c);
                    emails.add(CustomizationLineItemController.createMail(
                        q.Technical_Sales_Owner__c, q.Id, templateId
                    ));
                }
            }
            else if (q.IPQ_Sub_Stage__c == 'Proposal Sent') {
                if (q.Requested_By__c != null) {
                    System.debug('Adding email for Requested By: ' + q.Requested_By__c);
                    emails.add(CustomizationLineItemController.createMail(
                        q.Requested_By__c, q.Id, templateId
                    ));
                }
            }
        }

        return emails;
    }

    private static Boolean isIgnoredStage(String stage) {
        return new Set<String>{
            'IPQ Draft', 'Proposal Revision', 'Closed-Won', 'Closed-Lost'
        }.contains(stage);
    }

    private static Boolean isCEOStage(String stage) {
        return new Set<String>{
            'IPQ Submitted', 'Executive Review'
        }.contains(stage);
    }

    private static Boolean isTechSalesStage(String stage) {
        return new Set<String>{
            'Proposal Finalization', 'Scoping & Discovery'
        }.contains(stage);
    }

    private static Id getEmailTemplateId() {
        return [
            SELECT Id FROM EmailTemplate
            WHERE DeveloperName = 'IPQ_Escalation_Email'
            LIMIT 1
        ].Id;
    }

    private static Id getCEOUserId() {
        return [
            SELECT Id 
                FROM User 
                WHERE IsActive = true 
                  AND Id IN (
                    SELECT AssigneeId 
                    FROM PermissionSetAssignment 
                    WHERE PermissionSet.Label = 'Management'
                  ) 
                LIMIT 1
        ].Id;
    }

    private static Date getBusinessDaysBack(Date startDate, Integer daysBack) {
        Date result = startDate;
        Integer count = 0;

        while (count < daysBack) {
            result = result.addDays(-1);

            Integer dayOfWeek = Integer.valueOf(
                DateTime.newInstance(result, Time.newInstance(0,0,0,0)).format('u')
            );

            if (dayOfWeek < 6) {
                count++;
            }
        }
        return result;
    }
}