public with sharing class LMSEmailService {

    public static void sendEmailUsingTemplate(
        String templateDeveloperName,
        List<Id> userIds,
        Id whatId
    ){

        if(userIds == null || userIds.isEmpty()){
            return;
        }

        EmailTemplate template = [
            SELECT Id
            FROM EmailTemplate
            WHERE DeveloperName = :templateDeveloperName
            LIMIT 1
        ];

        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();

        for(Id userId : userIds){

            Messaging.SingleEmailMessage mail =
                new Messaging.SingleEmailMessage();

            mail.setTemplateId(template.Id);
            mail.setTargetObjectId(userId);
            mail.setWhatId(whatId);
            mail.setSaveAsActivity(false);

            emails.add(mail);
        }

        if(!emails.isEmpty()){
            Messaging.sendEmail(emails);
        }
    }

    public static List<Id> getPublicGroupUsers(
        String groupDeveloperName
    ){

        List<Id> userIds = new List<Id>();

        Group grp = [
            SELECT Id
            FROM Group
            WHERE DeveloperName = :groupDeveloperName
            LIMIT 1
        ];

        for(GroupMember gm : [
            SELECT UserOrGroupId
            FROM GroupMember
            WHERE GroupId = :grp.Id
        ]){
            userIds.add(gm.UserOrGroupId);
        }

        return userIds;
    }
}