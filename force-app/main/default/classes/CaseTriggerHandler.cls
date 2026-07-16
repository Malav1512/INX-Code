/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CaseTriggerHandler
 * Author          : <YourName>
 * Created Date    : Feb 27, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 27, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 27, 2026  │ khuman singh   │ make change in the trigger constructor as the context are added in the future 
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public with sharing class CaseTriggerHandler extends BaseTriggerHandler {

    private DeskComMigrationSetting__c settings = DeskComMigrationSetting__c.getOrgDefaults();
	private List<Case> newCases;
	private List<Case> oldCases;
    private Map<Id, Case> newMap;
	private Map<Id, Case> oldMap;

	public CaseTriggerHandler( List<Case> newList, List<Case> oldList, Map<Id, Case> newMap, Map<Id, Case> oldMap){
    this.newCases = newList;
    this.oldCases = oldList;
    this.newMap  = newMap;
    this.oldMap  = oldMap;
}
    /* ================= BEFORE INSERT ================= */

    public override void beforeInsert() {

        if (!TriggerExecutionGuard.shouldRun('Case_beforeInsert')) return;

        if (settings != null && settings.isMigrationEnable__c) {
            normalizeLabels(newCases);
        } else {
			assignDeskIds(newCases);
            defaultLabels(newCases);
        }
    }
	/* ================= AFTER INSERT ================= */
	 public override void afterInsert() {

        if (!TriggerExecutionGuard.shouldRun('Case_afterInsert')) return;
        if (settings != null && settings.isMigrationEnable__c) {
            return;
        }
        AutoResponseQueueable.enqueue(newMap.keySet());
    }

    /* ================= BEFORE UPDATE ================= */

    public override void beforeUpdate() {

        if (!TriggerExecutionGuard.shouldRun('Case_beforeUpdate')) return;

        if (settings != null && settings.isMigrationEnable__c) return;

        updateOpenAge();
        handleLabelChange();
    }
	 

    /* ================= PRIVATE METHODS ================= */

    public static void sendAutoResponse(List<Case> newCases){


        if(newCases.isEmpty()) {
            return;
        }
        OrgWideEmailAddress owea =[select id,Address from OrgWideEmailAddress Where DisplayName ='Invixium Technical Services' ];
        // ⭐ Get template once
        EmailTemplate template = [
            SELECT Id, DeveloperName
            FROM EmailTemplate
            WHERE DeveloperName = 'Auto_Response_Email_to_Customer'
            LIMIT 1
        ];

        // ⭐ Collect cases needing thread reply (no parent)
        Set<Id> caseIdsNeedingThread = new Set<Id>();
        for(Case c : newCases){
            if(c.ParentId == null){
                caseIdsNeedingThread.add(c.Id);
            }
        }

        // ⭐ Fetch latest inbound email for thread headers
        Map<Id, EmailMessage> inboundMap = new Map<Id, EmailMessage>();

        if(!caseIdsNeedingThread.isEmpty()){
            for(EmailMessage em : [
                SELECT ParentId, ThreadIdentifier, MessageIdentifier
                FROM EmailMessage
                WHERE ParentId IN :caseIdsNeedingThread
                AND Incoming = true
                ORDER BY CreatedDate DESC
            ]){
                if(!inboundMap.containsKey(em.ParentId)){
                    inboundMap.put(em.ParentId, em);
                }
            }
        }

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for(Case c : newCases){
            Boolean hasContact = c.ContactId != null;
            Boolean hasEmail = !String.isBlank(c.SuppliedEmail);

            if(!hasContact && !hasEmail){
                continue;
            }

            Id targetContactId = hasContact ? c.ContactId : null;
            String recipientEmail = hasContact ? null : c.SuppliedEmail;

            // ⭐ Render template (works with or without contact)
            Messaging.SingleEmailMessage rendered = Messaging.renderStoredEmailTemplate( template.Id, targetContactId, c.Id );

            String html = rendered.getHtmlBody();
            String subject = rendered.getSubject();
            // ⭐ Fallback Contact merge fields
            if(targetContactId == null){

                String name = String.isBlank(c.SuppliedName) ? 'Customer' : c.SuppliedName;

                Map<String,String> fallback = new Map<String,String>{
                    '{!Contact.Name}' => name,
                    '{!Contact.FirstName}' => name
                };
                for(String key : fallback.keySet()){
                    if(html != null){
                        html = html.replace(key, fallback.get(key));
                    }
                    if(subject != null){
                        subject = subject.replace(key, fallback.get(key));
                    }
                }
            }
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            // ⭐ Recipient logic
            if(targetContactId != null){
                mail.setTargetObjectId(targetContactId);
                mail.setWhatId(c.Id);
            } else {
                mail.setToAddresses(new String[]{ recipientEmail });
            }
            mail.setOrgWideEmailAddressId(owea.Id);

            mail.setSubject(subject);
            mail.setHtmlBody(html);
            mail.setSaveAsActivity(true);

            // ⭐ Thread logic
            if(c.ParentId == null){
                EmailMessage inbound = inboundMap.get(c.Id);

                if(inbound != null){
                    mail.setInReplyTo(inbound.MessageIdentifier);
                    mail.setReferences(inbound.MessageIdentifier);
                }
            }

            emails.add(mail);
        }


        if(!emails.isEmpty()){
            Messaging.SendEmailResult[] results = Messaging.sendEmail(emails);
        } 
    }



	private void assignDeskIds(List<Case> newCases) {

		Integer lastDeskId = 0;
		AggregateResult result =[SELECT MAX(Desk_Id__c) maxId FROM Case];

		if (result.get('maxId') != null) {
			lastDeskId = Integer.valueOf(result.get('maxId'));
		}

		for (Case c : newCases) {
			if (!String.isBlank(c.Subject) &&
				!c.Subject.contains('Case ID #')) {
				lastDeskId++;
				c.Desk_Id__c = lastDeskId;
			}
		}
	}

    private void normalizeLabels(List<Case> casesList) {
        for (Case c : casesList) {
            if (!String.isBlank(c.Labels__c)) {
                c.Labels__c = c.Labels__c.replace(', ', ',')
                                         .replace(' ,', ',');
            }
        }
    }

    private void defaultLabels(List<Case> casesList) {
        for (Case c : casesList) {
            if (String.isBlank(c.Labels__c)) {
                c.Labels__c = c.Labels_Pickval__c;
            }
        }
    }

    private void updateOpenAge() {

        for (Case c : newCases) {

            Case oldCase = oldMap.get(c.Id);

            if (oldCase.Status == 'Open' &&
                oldCase.Status != c.Status) {

                c.Open_Age_LastValue__c =
                    oldCase.Case_Current_Open_Age__c;

                String currentAge = getCountryIdleAge(c, oldCase);

                c.Case_Open_Age_Total__c =
                    calculateTotalAge(
                        c.Case_Open_Age_Total__c,
                        currentAge
                    );
            }
        }
    }

    private String getCountryIdleAge(Case c, Case oldCase) {

        if (c.Country_Assignment__c == 'India') {
            return String.valueOf(oldCase.Idle_Case_Age_India__c);
        }

        if (c.Country_Assignment__c == 'Canada') {
            return String.valueOf(oldCase.Idle_Case_Age_Canada__c);
        }

        return null;
    }

    private String calculateTotalAge(String oldTotal, String currentAge) {

        Integer totalMinutes = parseMinutes(oldTotal)
                             + parseMinutes(currentAge);

        Integer hours = totalMinutes / 60;
        Integer minutes = Math.mod(totalMinutes, 60);

        return hours + ' Hours ' + minutes + ' minutes';
    }

    private Integer parseMinutes(String timeStr) {
    
        if (String.isBlank(timeStr)) {
            return 0;
        }
    
        Integer total = 0;
    
        List<String> parts = timeStr.split('Hours');
    
        // Parse hours safely
        if (parts.size() > 0 && String.isNotBlank(parts[0])) {
            try {
                total += Integer.valueOf(parts[0].trim()) * 60;
            } catch (Exception e) {
                // Optional: add debug log
            }
        }
    
        // Parse minutes safely
        if (parts.size() > 1) {
            List<String> mins = parts[1].split('minutes');
    
            if (mins.size() > 0 && String.isNotBlank(mins[0])) {
                try {
                    total += Integer.valueOf(mins[0].trim());
                } catch (Exception e) {
                    // Optional: add debug log
                }
            }
        }
    
        return total;
    }

    private void handleLabelChange() {

        for (Case c : newCases) {

            Case oldCase = oldMap.get(c.Id);

            if (c.Labels_Pickval__c != oldCase.Labels_Pickval__c) {

                if (String.isBlank(c.Labels__c)) {
                    c.Labels__c = c.Labels_Pickval__c;
                } else {
                    c.Labels__c = c.Labels__c + ',' + c.Labels_Pickval__c;
                }
            }
        }
    }
}