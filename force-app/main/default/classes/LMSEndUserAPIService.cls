/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-13-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class LMSEndUserAPIService {

    public static void createEndUser(Id accountId, Boolean isManualApproval) {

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
                   MiddleName__c,
                   LastName,
                   Email,
                   Title,
                   MobilePhone,
                   Phone
            FROM Contact
            WHERE AccountId = :accountId
        ];
        System.debug('AccountID :' +acc.Id);

        List<Partner_Enduser_Relationship__c> relationships = [
            SELECT Id,
                Partner_CID_For__c,
                Partner_Account__c,
                LMS_Status__c
            FROM Partner_Enduser_Relationship__c
            WHERE End_User_Account__c = :acc.Id
        ];
        System.debug('Relationships : ' + relationships);

        List<String> partnerCids = new List<String>();
        for(Partner_Enduser_Relationship__c rel : relationships){
            if(String.isNotBlank(rel.Partner_CID_For__c)){
                partnerCids.add(rel.Partner_CID_For__c);
            }
        }
        System.debug('partnerCids :' +partnerCids);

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
        String requestBody = JSON.serialize(payload);
        req.setBody(requestBody);

        try {
            HttpResponse response = new Http().send(req);

            System.debug('LMS Response: ' + response.getBody());

            if(response.getStatusCode() == 200){

                Map<String,Object> result = (Map<String,Object>) JSON.deserializeUntyped(response.getBody());

                Boolean success = (Boolean)result.get('success');

                if(success){

                    Map<String,Object> data = (Map<String,Object>) result.get('data');

                    Integer lmsEndUserId = Integer.valueOf(String.valueOf( data.get('LMS_EndUserId')));

                    // ---------------------------------
                    // Update Account, Contacts, and Relationships under recursion guard
                    // ---------------------------------

                    try {
                        LMSEndUserHandler.isSyncing = true;

                        if (acc.LMS_End_User_Id__c != String.valueOf(lmsEndUserId)) {
                            update new Account(
                                Id = acc.Id,
                                LMS_End_User_Id__c = String.valueOf(lmsEndUserId)
                            );
                        }

                        // ---------------------------------
                        // Update Contacts
                        // ---------------------------------

                        List<Contact> contactsToUpdate = new List<Contact>();
                        List<Object> responseContacts = (List<Object>) data.get('contacts');
                        Map<Id, Contact> existingContactsMap = new Map<Id, Contact>(contacts);

                        for(Object obj : responseContacts){
                            Map<String,Object> contactData = (Map<String,Object>)obj;
                            String sfContactId = String.valueOf(contactData.get('SF_ContactId'));
                            Integer lmsContactId = Integer.valueOf(String.valueOf(contactData.get('LMS_ContactId')));

                            Contact existingCon = existingContactsMap.get(sfContactId);
                            if (existingCon != null && existingCon.LMS_ContactId__c != String.valueOf(lmsContactId)) {
                                contactsToUpdate.add(
                                    new Contact(
                                        Id = sfContactId,
                                        LMS_ContactId__c = String.valueOf(lmsContactId)
                                    )
                                );
                            }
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

                        List<Partner_Enduser_Relationship__c> relationshipsToUpdate = new List<Partner_Enduser_Relationship__c>();
                        for(Partner_Enduser_Relationship__c rel : partnerRelationships){
                            if (rel.LMS_End_User_Id__c != lmsEndUserId || rel.LMS_Status__c != 'Approved') {
                                rel.LMS_End_User_Id__c = lmsEndUserId;
                                rel.LMS_Status__c = 'Approved';
                                relationshipsToUpdate.add(rel);
                            }
                        }

                        if(!relationshipsToUpdate.isEmpty()){
                            update relationshipsToUpdate;
                        }
                    } finally {
                        LMSEndUserHandler.isSyncing = false;
                    }

                    // ---------------------------------
                    // Send Email
                    // ---------------------------------

                    if (String.isBlank(acc.LMS_End_User_Id__c)) {
                        List<Id> recipients = new List<Id>();
                        recipients.add(acc.CreatedById);
                        if (acc.CreatedBy.AccountId != null) {
                            for (User u : [
                                SELECT Id 
                                FROM User 
                                WHERE AccountId = :acc.CreatedBy.AccountId 
                                AND IsActive = true
                            ]) {
                                if (u.Id != acc.CreatedById) {
                                    recipients.add(u.Id);
                                }
                            }
                        }

                        LMSEmailService.sendEmailUsingTemplate(
                            'LMS_End_User_Approve_Reject_Template',
                            recipients,
                            acc.Id
                        );
                    }
                    // ---------------------------------
                    // Publish Success Toast Platform Event (manual approval only)
                    // ---------------------------------
                    if (isManualApproval) {
                        EventBus.publish(new LMS_Toast_Event__e(
                            Toast_Type__c = 'success',
                            Title__c = 'End User Synced to LMS',
                            Message__c = 'End User "' + acc.Name + '" was successfully registered in LMS.',
                            Record_Id__c = acc.Id,
                            Target_User_Id__c = UserInfo.getUserId()
                        ));
                    }
                    LMSServerApi.createPayload(requestBody, 'SUCCESS', 'LMSEndUser', null);
                } else {
                    // LMS returned success = false
                    String errMsg = result.containsKey('message') ? (String)result.get('message') : 'LMS rejected the End User sync.';
                    LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSEndUser', errMsg);
                    if (isManualApproval) {
                        EventBus.publish(new LMS_Toast_Event__e(
                            Toast_Type__c = 'error',
                            Title__c = 'LMS Sync Failed',
                            Message__c = 'LMS rejected the End User sync for "' + acc.Name + '". Please check LMS configuration.',
                            Record_Id__c = acc.Id,
                            Target_User_Id__c = UserInfo.getUserId()
                        ));
                    }
                }
            } else {
                // Non-200 HTTP status
                String httpErr = 'HTTP ' + response.getStatusCode() + ': ' + response.getBody();
                LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSEndUser', httpErr);
                if (isManualApproval) {
                    EventBus.publish(new LMS_Toast_Event__e(
                        Toast_Type__c = 'error',
                        Title__c = 'LMS API Error',
                        Message__c = 'LMS API returned status ' + response.getStatusCode() + ' for End User "' + acc.Name + '".',
                        Record_Id__c = acc.Id,
                        Target_User_Id__c = UserInfo.getUserId()
                    ));
                }
            }
        } catch (Exception e) {
            String errMsg = e.getTypeName() + ': ' + e.getMessage() + '\n' + e.getStackTraceString();
            LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSEndUser', errMsg);
            if (isManualApproval) {
                EventBus.publish(new LMS_Toast_Event__e(
                    Toast_Type__c = 'error',
                    Title__c = 'LMS Sync Exception',
                    Message__c = 'An exception occurred during LMS sync: ' + e.getMessage(),
                    Record_Id__c = accountId,
                    Target_User_Id__c = UserInfo.getUserId()
                ));
            }
        }
    }
}