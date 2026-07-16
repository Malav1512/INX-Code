/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-13-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class LMSServerApi {
    
    public static void createServer(Id serverId, Boolean isManualApproval) {
        String requestBody = '';
        try {
            Server__c serv = [
                SELECT Id,
                Name,
                SF_ServerId__c,
                ServerId__c,
                MachineKey__c,
                Description__c,
                ServerEnvironment__c,
                OperatingSystem__c,
                Account__c,
                CreatedById,
                CreatedBy.AccountId,
                CreatedBy.UserType
                FROM Server__c 
                WHERE Id = :serverId
                LIMIT 1
            ];
            
            Id accountId = serv.Account__c;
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
                CreatedById,
                CreatedBy.AccountId,
                CreatedBy.UserType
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
                Partner_CID_For__c,
                Partner_Account__c,
                LMS_Status__c
                FROM Partner_Enduser_Relationship__c
                WHERE End_User_Account__c = :acc.Id
            ];
            
            List<String> partnerCids = new List<String>();
            for(Partner_Enduser_Relationship__c rel : relationships){
                if(String.isNotBlank(rel.Partner_CID_For__c)){
                    partnerCids.add(rel.Partner_CID_For__c);
                }
            }
            // Get token from your existing service
            String accessToken = LMSAuthService.getAccessToken();
            
            Map<String,Object> payload = new Map<String,Object>();
            
            // SF_ServerId is required by LMS API — use Salesforce record Id as fallback if field is blank
            // NOTE: Do NOT do DML here before the callout — that causes "uncommitted work pending" error
            // SF_ServerId__c is saved together with ServerId__c AFTER the API call succeeds (below)
            String sfServerId = String.isNotBlank(serv.SF_ServerId__c) ? serv.SF_ServerId__c : serv.Id;

            payload.put('LMS_EndUserId', String.isBlank(acc.LMS_End_User_Id__c) ? 0 : Integer.valueOf(acc.LMS_End_User_Id__c));
            payload.put('SF_ServerId', sfServerId);
            payload.put('name', serv.Name);
            payload.put('machineCode', serv.MachineKey__c);
            payload.put('description', serv.Description__c != null ? serv.Description__c : '');
            // LMS API expects integers for operatingSystem and serverEnvironment, not strings
            payload.put('serverEnviornment', String.isNotBlank(serv.ServerEnvironment__c) ? Integer.valueOf(serv.ServerEnvironment__c) : null);
            payload.put('operatingSystem', String.isNotBlank(serv.OperatingSystem__c) ? Integer.valueOf(serv.OperatingSystem__c) : null);
            payload.put('partners', partnerCids);
            
            System.debug('LMS Server Payload: ' + JSON.serialize(payload));
            System.debug('LMS LMS_EndUserId: ' + acc.LMS_End_User_Id__c);
            System.debug('LMS partnerCids: ' + partnerCids);
            
            HttpRequest req = new HttpRequest();
            String Endpoint = Label.LMS_URL + '/api/v1/customers/upsertserver';
            req.setEndpoint(Endpoint);
            req.setMethod('POST');
            req.setHeader('Authorization','Bearer ' + accessToken);
            req.setHeader('Content-Type','application/json');
            requestBody = JSON.serialize(payload);
            req.setBody(requestBody);
            
            HttpResponse response = new Http().send(req);
            
            System.debug('LMS Response: ' + response.getBody());
            
            if(response.getStatusCode() == 200){
                 System.debug('LMS: ' + response.getBody());
                
                Map<String,Object> result = (Map<String,Object>) JSON.deserializeUntyped(response.getBody());
                
                Boolean success = (Boolean)result.get('success');
                
                if(success){
                    
                    Map<String,Object> data = (Map<String,Object>) result.get('data');
                    System.debug('LMS data: ' + data);
                    
                    Integer LMS_ServerId = Integer.valueOf(String.valueOf(data.get('LMS_ServerId')));
                    System.debug('LMS LMS_ServerId: ' + LMS_ServerId);
                    
                    // ---------------------------------
                    // IMMEDIATELY save ServerId__c AND SF_ServerId__c (if it was blank) after API success
                    // All DML must happen AFTER callouts — never before
                    // ---------------------------------
                    Server__c serverToUpdate = new Server__c(Id = serv.Id, ServerId__c = LMS_ServerId);
                    if (String.isBlank(serv.SF_ServerId__c)) {
                        serverToUpdate.SF_ServerId__c = serv.Id; // backfill SF_ServerId__c for future calls
                    }
                    
                    if (data.containsKey('machineCode') && data.get('machineCode') != null) {
                        serverToUpdate.MachineKey__c = String.valueOf(data.get('machineCode'));
                    } else if (data.containsKey('machineKey') && data.get('machineKey') != null) {
                        serverToUpdate.MachineKey__c = String.valueOf(data.get('machineKey'));
                    }
                    
                    if (data.containsKey('serverEnviornment') && data.get('serverEnviornment') != null) {
                        serverToUpdate.ServerEnvironment__c = String.valueOf(data.get('serverEnviornment'));
                    } else if (data.containsKey('serverEnvironment') && data.get('serverEnvironment') != null) {
                        serverToUpdate.ServerEnvironment__c = String.valueOf(data.get('serverEnvironment'));
                    }
                    
                    if (data.containsKey('operatingSystem') && data.get('operatingSystem') != null) {
                        serverToUpdate.OperatingSystem__c = String.valueOf(data.get('operatingSystem'));
                    }
                    if (data.containsKey('version') && data.get('version') != null) {
                        serverToUpdate.Version__c = String.valueOf(data.get('version'));
                    }
                    if (data.containsKey('deviceCount') && data.get('deviceCount') != null) {
                        serverToUpdate.DeviceCount__c = Integer.valueOf(String.valueOf(data.get('deviceCount')));
                    }
                    if (data.containsKey('isActive') && data.get('isActive') != null) {
                        serverToUpdate.IsActive__c = Boolean.valueOf(data.get('isActive'));
                    }
                    
                    // We defer DML updates (Server__c, EventBus, Email) until AFTER the second callout to avoid System.CalloutException


                    // ---------------------------------
                    // Second API call: GET /endusers?LMS_EndUserId=X — fetch & sync licenses for this specific end user
                    // IMPORTANT: Filter by LMS_EndUserId so we only get this end user's data (incl. licenses).
                    // Calling /endusers without a filter returns ALL end users — the target server/licenses
                    // may not appear in a paginated response, causing licenses to never be inserted.
                    // ---------------------------------
                    try {
                        HttpRequest req1 = new HttpRequest();
                        String lmsEndUserId = String.valueOf(acc.LMS_End_User_Id__c != null ? acc.LMS_End_User_Id__c : '0');
                        String Endpoint1 = Label.LMS_URL + '/api/v1/endusers?LMS_EndUserId=' + EncodingUtil.urlEncode(lmsEndUserId, 'UTF-8') + '&pageSize=1&page=1';
                        req1.setEndpoint(Endpoint1);
                        req1.setMethod('GET');
                        req1.setHeader('Authorization','Bearer ' + accessToken);
                        req1.setHeader('Content-Type', 'application/json');
                        HttpResponse response1 = new Http().send(req1);
                        
                        System.debug('LMS response101: ' + response1.getBody());
                        System.debug('LMS response1.getStatusCode() : ' + response1.getStatusCode());
                        
                        if(response1.getStatusCode() == 200){
                            
                            Map<String,Object> result1 =
                                (Map<String,Object>)JSON.deserializeUntyped(response1.getBody());
                            
                            if((Boolean)result1.get('success')){
                                System.debug('LMS data: ' + result1.get('data'));
                                // The 'data' field can be a single Map (when filtered by LMS_EndUserId) or a List.
                                // Normalize to List<Object> so the loop below works for both shapes.
                                List<Object> endUsers = new List<Object>();
                                Object rawData = result1.get('data');
                                if (rawData instanceof List<Object>) {
                                    endUsers = (List<Object>) rawData;
                                } else if (rawData instanceof Map<String,Object>) {
                                    endUsers.add(rawData);
                                }
                                
                                List<License__c> licensesToInsert = new List<License__c>();
                                
                                for(Object endUserObj : endUsers){
                                    
                                    Map<String,Object> endUser =
                                        (Map<String,Object>)endUserObj;
                                    
                                    List<Object> servers =
                                        (List<Object>)endUser.get('servers');
                                    System.debug('LMS servers: ' + servers);
                                    
                                    if (servers != null) {
                                        for(Object serverObj : servers){
                                            
                                            Map<String,Object> server =
                                                (Map<String,Object>)serverObj;
                                            
                                            Integer lmsServerId =
                                                Integer.valueOf(String.valueOf(server.get('LMS_ServerId')));
                                            System.debug('LMS lmsServerId: ' + lmsServerId);
                                            
                                            if (lmsServerId == LMS_ServerId) {
                                                List<Object> licenses =
                                                    (List<Object>)server.get('licenses');
                                                System.debug('LMS licenses: ' + licenses);
                                                
                                                if (licenses != null) {
                                                    for(Object licenseObj : licenses){
                                                        
                                                        Map<String,Object> lic =
                                                            (Map<String,Object>)licenseObj;
                                                        
                                                        License__c licRec = new License__c();
                                                        
                                                        licRec.Server__c           = serv.id;
                                                        licRec.End_User_Account__c = acc.Id;
                                                        
                                                        licRec.License_Detail_ID__c = lic.get('licenseDetailId') != null ? String.valueOf(lic.get('licenseDetailId')) : null;
                                                        
                                                        licRec.ModuleId__c =
                                                            Integer.valueOf(String.valueOf(lic.get('moduleId')));
                                                        
                                                        licRec.ModuleName__c =
                                                            String.valueOf(lic.get('moduleName'));
                                                        
                                                        licRec.LicenseTypeName__c =
                                                            String.valueOf(lic.get('licenseTypeName'));
                                                        
                                                        licRec.LicenseKey__c =
                                                            String.valueOf(lic.get('licenseKey'));
                                                        
                                                        licRec.Volume__c =
                                                            Integer.valueOf(String.valueOf(lic.get('volume')));
                                                            
                                                        licRec.LimitUsageDays__c = lic.get('limitUsageDays') != null ? Integer.valueOf(String.valueOf(lic.get('limitUsageDays'))) : null;
                                                        licRec.SONumber__c = lic.get('soNumber') != null ? String.valueOf(lic.get('soNumber')) : null;
                                                        licRec.SOLineItemNumber__c = lic.get('soLineItemNumber') != null ? String.valueOf(lic.get('soLineItemNumber')) : null;
                                                        
                                                        String dateExpiresUTC = lic.get('dateExpires_UTC') != null ? String.valueOf(lic.get('dateExpires_UTC')) : null;
                                                        String dateExpiresIST = lic.get('dateExpires_IST') != null ? String.valueOf(lic.get('dateExpires_IST')) : null;
                                                        
                                                        if (String.isNotBlank(dateExpiresUTC)) {
                                                            licRec.DateExpires__c = parseDateTime(dateExpiresUTC);
                                                        }
                                                        if (String.isNotBlank(dateExpiresIST)) {
                                                            licRec.dateExpiresIST__c = parseDateTime(dateExpiresIST);
                                                        }
                                                        
                                                        licensesToInsert.add(licRec);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                System.debug('LMS licensesToInsert: ' + licensesToInsert);
                                 if(!licensesToInsert.isEmpty()){
                                     LMSEndUserHandler.isSyncing = true;
                                     try {
                                         // Delete old licenses first to avoid duplicates
                                         delete [SELECT Id FROM License__c WHERE Server__c = :serv.Id];
                                         insert licensesToInsert;
                                     } finally {
                                         LMSEndUserHandler.isSyncing = false;
                                     }
                                 }
                            }
                            
                            // Update PartnerEnduser relationship status to Approved
                            List<Partner_Enduser_Relationship__c> partnerRelationships = [
                                SELECT Id,
                                Partner_Account__c,
                                End_User_Account__c,
                                LMS_End_User_Id__c,
                                LMS_Status__c
                                FROM Partner_Enduser_Relationship__c
                                WHERE End_User_Account__c = :acc.Id LIMIT 1
                            ];
                            
                            for(Partner_Enduser_Relationship__c rel : partnerRelationships){
                                rel.LMS_Status__c = 'Approved';
                            }
                            
                             if(!partnerRelationships.isEmpty()){
                                 LMSEndUserHandler.isSyncing = true;
                                 try {
                                     update partnerRelationships;
                                 } finally {
                                     LMSEndUserHandler.isSyncing = false;
                                 }
                             }
                        } else {
                            // Log non-200 from /endusers but do NOT fail the whole sync
                            System.debug('LMS GET /endusers returned status: ' + response1.getStatusCode() + ' — licenses not synced.');
                            createPayload(requestBody, 'ERROR', 'LMSServerLicenseSync', 'GET /endusers HTTP ' + response1.getStatusCode() + ': ' + response1.getBody());
                        }
                    } catch (Exception licEx) {
                        // Log license sync failure but do NOT propagate — ServerId is already saved
                        System.debug('LMS license sync error (non-blocking): ' + licEx.getMessage());
                        createPayload(requestBody, 'ERROR', 'LMSServerLicenseSync', licEx.getMessage());
                    }

                    // ---------------------------------
                    // Perform all DMLs (Server update, Toast, Email) AFTER callouts
                    // ---------------------------------
                     LMSEndUserHandler.isSyncing = true;
                     try {
                         update serverToUpdate;
                     } finally {
                         LMSEndUserHandler.isSyncing = false;
                     }
                    
                    if (isManualApproval) {
                        EventBus.publish(new LMS_Toast_Event__e(
                            Toast_Type__c = 'success',
                            Title__c = 'Server Synced to LMS',
                            Message__c = 'Server "' + serv.Name + '" was successfully registered in LMS. Server ID: ' + LMS_ServerId,
                            Record_Id__c = serv.Id,
                            Target_User_Id__c = UserInfo.getUserId()
                        ));
                    }

                    if (serv.ServerId__c == null && serv.CreatedBy.UserType == 'PowerPartner' && acc.CreatedBy.UserType == 'PowerPartner') {
                        List<Id> recipients = new List<Id>();
                        recipients.add(serv.CreatedById);
                        if (serv.CreatedBy.AccountId != null) {
                            for (User u : [
                                SELECT Id 
                                FROM User 
                                WHERE AccountId = :serv.CreatedBy.AccountId 
                                AND IsActive = true
                            ]) {
                                if (u.Id != serv.CreatedById) {
                                    recipients.add(u.Id);
                                }
                            }
                        }
                        LMSEmailService.sendEmailUsingTemplate(
                            'LMS_Server_Approve_Reject_Template',
                            recipients,
                            serv.Id
                        );
                    }

                    createPayload(requestBody, 'SUCCESS', 'LMSServer', null);
                } else {
                    // LMS returned success = false
                    String errMsg = (String) result.get('errorMessage');
                    if (String.isBlank(errMsg)) {
                        errMsg = 'LMS rejected the server sync.';
                    }
                    createPayload(requestBody, 'ERROR', 'LMSServer', errMsg);
                    if (isManualApproval) {
                        EventBus.publish(new LMS_Toast_Event__e(
                            Toast_Type__c = 'error',
                            Title__c = 'LMS Server Sync Failed',
                            Message__c = 'LMS rejected the server sync for "' + serv.Name + '". Please check LMS configuration.',
                            Record_Id__c = serv.Id,
                            Target_User_Id__c = UserInfo.getUserId()
                        ));
                    }
                }
            } else {
                // Non-200 HTTP status — include full LMS response body in toast so admin can see exact error
                String lmsResponseBody = response.getBody();
                String httpErr = 'HTTP ' + response.getStatusCode() + ': ' + lmsResponseBody;
                createPayload(requestBody, 'ERROR', 'LMSServer', httpErr);
                // Try to extract a readable error message from the response JSON
                String lmsErrorMsg = lmsResponseBody;
                try {
                    Map<String,Object> errResult = (Map<String,Object>) JSON.deserializeUntyped(lmsResponseBody);
                    if (errResult.containsKey('message')) {
                        lmsErrorMsg = (String) errResult.get('message');
                    } else if (errResult.containsKey('error')) {
                        lmsErrorMsg = (String) errResult.get('error');
                    } else if (errResult.containsKey('errorMessage')) {
                        lmsErrorMsg = (String) errResult.get('errorMessage');
                    }
                } catch (Exception parseEx) {
                    // response body was not JSON — use raw body
                }
                if (isManualApproval) {
                    EventBus.publish(new LMS_Toast_Event__e(
                        Toast_Type__c = 'error',
                        Title__c = 'LMS API Error (HTTP ' + response.getStatusCode() + ')',
                        Message__c = lmsErrorMsg,
                        Record_Id__c = serv.Id,
                        Target_User_Id__c = UserInfo.getUserId()
                    ));
                }
            }
        } catch (Exception e) {
            String errMsg = e.getTypeName() + ': ' + e.getMessage() + '\n' + e.getStackTraceString();
            createPayload(requestBody, 'ERROR', 'LMSServer', errMsg);
            if (isManualApproval) {
                EventBus.publish(new LMS_Toast_Event__e(
                    Toast_Type__c = 'error',
                    Title__c = 'LMS Sync Exception',
                    Message__c = 'An exception occurred during LMS sync: ' + e.getMessage(),
                    Record_Id__c = serverId,
                    Target_User_Id__c = UserInfo.getUserId()
                ));
            }
        }
    }

    public static void createPayload(String body, String status, String objectType, String jsonExec) {
        try {
            Payload_Object__c po = new Payload_Object__c();
            po.JSON__c = body;
            po.start_date__c = Date.today();
            po.Status__c = status;
            po.Object_Type__c = objectType;
            po.JSONException_Message__c = jsonExec;
            insert po;
        } catch (Exception ex) {
            System.debug(LoggingLevel.ERROR, 'LMSServerApi Logging Failed: ' + ex.getMessage());
        }
    }

    private static DateTime parseDateTime(String isoStr) {
        try {
            return (DateTime) JSON.deserialize('"' + isoStr + '"', DateTime.class);
        } catch (Exception e) { return null; }
    }
}