public with sharing class LMSServerApi {

    public static void createServer(Id accountId) {

        Server__c serv = [
            SELECT Id,
                   Name,
                   SF_ServerId__c,
                   MachineKey__c,
                   Description__c,
                   ServerEnvironment__c,
                   OperatingSystem__c,
                   Account__c
            FROM Server__c
            WHERE Account__c = :accountId
            LIMIT 1
        ];

        Account acc = [
            SELECT Id,
                   Name,
                   BillingCity,
                   BillingCountry,
                   Region__c,
                   LMS_Customization__c,
                   LMS_User_Count__c,
                   aliasName__c,
                   LMS_End_User_Id__c,
                   CreatedBy.AccountId
            FROM Account
            WHERE Id = :accountId
            LIMIT 1
        ];


         List<Contact> contacts = [
            SELECT Id,
                   LMS_ContactId__c,
                   FirstName,
                   LastName,
                   Email,
                   Title,
                   MobilePhone,
                   Phone
            FROM Contact
            WHERE AccountId = :accountId
        ];

        List<Partner_Enduser_Relationship__c> relationships = [
            SELECT Id,
                Partner_CID__c,
                Partner_Account__c,
                LMS_Status__c
            FROM Partner_Enduser_Relationship__c
            WHERE End_User_Account__c = :acc.Id
        ];

        List<String> partnerCids = new List<String>();
        for(Partner_Enduser_Relationship__c rel : relationships){
            if(String.isNotBlank(rel.Partner_CID__c)){
                partnerCids.add(rel.Partner_CID__c);
            }
        }
        // Get token from your existing service
        String accessToken = LMSAuthService.getAccessToken();

        Map<String,Object> payload = new Map<String,Object>();

        payload.put('LMS_EndUserId', String.isBlank(acc.LMS_End_User_Id__c) ? 0 : Integer.valueOf(acc.LMS_End_User_Id__c));
        payload.put('SF_ServerId',serv.Id);
        payload.put('name',serv.Name);
        payload.put('machineCode',serv.MachineKey__c);
        payload.put('description',serv.Description__c);
        payload.put('serverEnviornment',serv.ServerEnvironment__c);
        payload.put('operatingSystem',serv.OperatingSystem__c);
        payload.put('partners',partnerCids);


        HttpRequest req = new HttpRequest();
        String Endpoint = Label.LMS_URL + '/api/v1/customers/upsertserver';
        req.setEndpoint(Endpoint);
        req.setMethod('POST');
        req.setHeader('Authorization','Bearer ' + accessToken);
        req.setHeader('Content-Type','application/json');
        req.setBody(JSON.serialize(payload));

        HttpResponse response = new Http().send(req);

        System.debug('LMS Response: ' + response.getBody());

        if(response.getStatusCode() == 200){

            Map<String,Object> result = (Map<String,Object>) JSON.deserializeUntyped(response.getBody());

            Boolean success = (Boolean)result.get('success');

            if(success){

                Map<String,Object> data = (Map<String,Object>) result.get('data');

                Integer lmsEndUserId = Integer.valueOf(String.valueOf( data.get('LMS_EndUserId')));

                // ---------------------------------
                // Update Account
                // ---------------------------------

                update new Account(
                    Id = acc.Id,
                    LMS_End_User_Id__c = String.valueOf(lmsEndUserId)
                );

                // ---------------------------------
                // Update Contacts
                // ---------------------------------

                List<Contact> contactsToUpdate = new List<Contact>();

                List<Object> responseContacts = (List<Object>) data.get('contacts');

                for(Object obj : responseContacts){

                    Map<String,Object> contactData = (Map<String,Object>)obj;

                    String sfContactId = String.valueOf(contactData.get('SF_ContactId'));
                    Integer lmsContactId = Integer.valueOf(String.valueOf(contactData.get('LMS_ContactId')));

                    contactsToUpdate.add(
                        new Contact(
                            Id = sfContactId,
                            LMS_ContactId__c = String.valueOf(lmsContactId)
                        )
                    );
                }

                if(!contactsToUpdate.isEmpty()){
                    update contactsToUpdate;
                }

                // ---------------------------------
                // Update Relationship Record
                // ---------------------------------

                List<Partner_Enduser_Relationship__c> partnerRelationships = [
                    SELECT Id,
                        Partner_Account__c,
                        End_User_Account__c,
                        LMS_End_User_Id__c,
                        LMS_Status__c
                    FROM Partner_Enduser_Relationship__c
                    WHERE End_User_Account__c = :acc.Id
                    AND Partner_Account__c = :acc.CreatedBy.AccountId LIMIT 1
                ];

                for(Partner_Enduser_Relationship__c rel : partnerRelationships){
                    rel.LMS_End_User_Id__c = lmsEndUserId;
                    rel.LMS_Status__c ='Approved';
                }

                if(!partnerRelationships.isEmpty()){
                    update partnerRelationships;
                }

                // ---------------------------------
                // Send Email
                // ---------------------------------

                List<Id> recipients = new List<Id>();

                recipients.add(acc.CreatedById);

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
            }
        }
    }
}