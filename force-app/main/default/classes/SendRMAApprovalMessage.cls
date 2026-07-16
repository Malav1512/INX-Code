public class SendRMAApprovalMessage{
    @InvocableMethod
    public static void sendRMApprovalEmail(List<Case> listCase) {
        if(listCase != null && listCase.size() > 0){
            Case currentCase = listCase.get(0);
            
            System.debug('currentCase 0: ' + currentCase.Id);
            System.debug('currentCase contactid ::: ' + currentCase.contactid); 
            try{
                EmailTemplate emailTemplate = [SELECT Id, Subject, HtmlValue, Body FROM EmailTemplate WHERE DeveloperName = 'VF_RMA_Approval1'];
                Messaging.SingleEmailMessage rendered =
                	Messaging.renderStoredEmailTemplate(emailTemplate.Id, null, currentCase.Id);
                User CurrUser =[SELECT id,email from User where Id =:UserInfo.getUserId()];
                rendered.setToAddresses(new List<String>{CurrUser.Email});
                List<Emailmessage> listEM = [select id, htmlbody, textbody from Emailmessage where parentid =: currentCase.Id order by createddate desc];
                String pastEmailMessage = '';
                if(listEM != null && listEM.size() > 0){
                    pastEmailMessage = listEM.get(0).htmlbody;
                }
                system.debug('@@@ pastEmailMessage :::' + pastEmailMessage);
                Savepoint sp = Database.setSavepoint();
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { rendered });
                Database.rollback(sp);
                System.debug('@@ currentEmailBody :::' + rendered.getHTMLBody());
                
                List<string> toAddress = new List<string>();
                List<string> ccAddress = new List<string>();
                toAddress.add('skapadia@invixium.com.invalid');
                toAddress.add('dpatel@invixium.com.invalid');
                ccAddress.add('dhakke@invixium.com.invalid');

                Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                
                email.setSubject(emailTemplate.subject);
                email.setWhatId(currentCase.Id);
                email.setToAddresses(toAddress);
                email.setCcAddresses(ccAddress);
                email.setHtmlBody(rendered.getHTMLBody() + pastEmailMessage);
                email.setSaveAsActivity(true);
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
            }catch(Exception error){
                system.debug('Error in sending approval Email ::' + error);
            }
        }
    }
}