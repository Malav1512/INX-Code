public with sharing class LMSEndUserAPIService {

    public static void createEndUser(Id accountId) {

        Account acc = [
            SELECT Id,
                   Name,
                   aliasName__c,
                   LMS_Customization__c,
                   BillingCity,
                   BillingCountry,
                   Region__c,
                   LMS_User_Count__c,
                   LMS_End_User_Id__c,
                   CreatedById,
                   CreatedBy.Email,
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
        payload.put('SF_EndUserId',acc.Id);
        payload.put('name',acc.Name);
        payload.put('aliasName',acc.aliasName__c);
        payload.put('customization',acc.LMS_Customization__c);
        payload.put('city',acc.BillingCity);
        payload.put('country',acc.BillingCountry);
        payload.put('territory',acc.Region__c);
        payload.put('userCount',acc.LMS_User_Count__c);
        payload.put('partners',partnerCids);

        List<Object> contactPayloads = new List<Object>();

        for(Contact con : contacts){

            contactPayloads.add(
                new Map<String,Object>{
                    'LMS_ContactId' => String.isBlank(con.LMS_ContactId__c) ? 0 : Integer.valueOf(con.LMS_ContactId__c),
                    'SF_ContactId' => con.Id,
                    'firstName' => con.FirstName,
                    'middleName' => con.MiddleName__c,
                    'lastName' => con.LastName,
                    'email' => con.Email,
                    'position' => con.Title,
                    'mobileNo' => con.MobilePhone,
                    'phoneExtensionNo' => con.Phone
                }
            );
        }

        payload.put('contacts',contactPayloads);

        HttpRequest req = new HttpRequest();
        String Endpoint = Label.LMS_URL + '/api/v1/endusers/upsert';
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