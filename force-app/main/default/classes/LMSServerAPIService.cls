/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-13-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class LMSServerAPIService {
    
    @AuraEnabled
    public static Boolean validateMachineKey(String machineCode) {
        String requestBody = '';
        try {
            String accessToken = LMSAuthService.getAccessToken();
            
            Map<String, Object> payload = new Map<String, Object>();
            payload.put('machineKey', machineCode);
            requestBody = JSON.serialize(payload);
            
            HttpRequest req = new HttpRequest();
            String endpoint = Label.LMS_URL + '/api/v1/machinekeys/validateMachineKey';
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');
            req.setBody(requestBody);
            
            HttpResponse response = new Http().send(req);
            System.debug('LMS Server Validation Response: ' + response.getBody());
            
            String responseBody = response.getBody();
            if (response.getStatusCode() == 200 || response.getStatusCode() == 201) {
                Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (result.containsKey('success')) {
                    Boolean success = (Boolean) result.get('success');
                    if (!success) {
                        String errMsg = result.containsKey('message') ? (String) result.get('message') : 'Invalid Machine Code in LMS.';
                        LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSServerValidation', errMsg);
                        throw new AuraHandledException(errMsg);
                    }
                    LMSServerApi.createPayload(requestBody, 'SUCCESS', 'LMSServerValidation', null);
                    return true;
                }
                LMSServerApi.createPayload(requestBody, 'SUCCESS', 'LMSServerValidation', null);
                return true; // fallback if successful status code but no explicit success flag
            } else {
                System.debug('LMS Error Status: ' + response.getStatusCode());
                String errMsg = 'LMS server returned status code ' + response.getStatusCode();
                try {
                    Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                    if (result.containsKey('message')) {
                        errMsg = (String) result.get('message');
                    } else if (result.containsKey('error')) {
                        errMsg = (String) result.get('error');
                    }
                } catch (Exception parseEx) {
                    if (String.isNotBlank(responseBody)) {
                        errMsg = responseBody;
                    }
                }
                LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSServerValidation', errMsg);
                throw new AuraHandledException(errMsg);
            }
        } catch (AuraHandledException ae) {
            throw ae;
        } catch (Exception e) {
            System.debug('Error validating machine key: ' + e.getMessage());
            LMSServerApi.createPayload(requestBody, 'ERROR', 'LMSServerValidation', e.getMessage());
            throw new AuraHandledException('Error connecting to LMS for validation: ' + e.getMessage());
        }
    }
}