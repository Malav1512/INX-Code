public with sharing class LMSAuthService {

    private static String accessToken;
    @TestVisible
    private static LMS_Authentication__mdt mockConfig;

    /**
     * Returns LMS Access Token
     */
    public static String getAccessToken() {

        if(String.isNotBlank(accessToken)) {
            return accessToken;
        }

        LMS_Authentication__mdt config = mockConfig;
        if(config == null) {
            config = LMS_Authentication__mdt.getInstance('LMS_Config');
        }
        if(config == null && Test.isRunningTest()) {
            config = (LMS_Authentication__mdt) JSON.deserialize(
                '{"DeveloperName":"LMS_Config","LMS_Base_URL__c":"https://example.com","ClientId__c":"client_id","Client_Secret__c":"client_secret"}',
                LMS_Authentication__mdt.class
            );
        }

        if(config == null) {
            throw new LMSAuthException(
                'LMS Authentication metadata record not found.'
            );
        }

        HttpRequest req = new HttpRequest();

        req.setEndpoint(
            config.LMS_Base_URL__c
        );

        req.setMethod('POST');

        req.setHeader(
            'Content-Type',
            'application/x-www-form-urlencoded'
        );

        String requestBody =
            'grant_type=client_credentials'
            + '&ClientId='
            + EncodingUtil.urlEncode(
                config.ClientId__c,
                'UTF-8'
            )
            + '&Secret='
            + EncodingUtil.urlEncode(
                config.Client_Secret__c,
                'UTF-8'
            );

        req.setBody(requestBody);

        Http http = new Http();
        HttpResponse response = http.send(req);

        if(response.getStatusCode() != 200) {

            throw new LMSAuthException(
                'Token Generation Failed. Status Code: '
                + response.getStatusCode()
                + ' Response: '
                + response.getBody()
            );
        }

        System.debug('LMS Auth Response: ' + response.getBody());

        Map<String,Object> result =
            (Map<String,Object>)
            JSON.deserializeUntyped(
                response.getBody()
            );

        accessToken = (String)result.get('accessToken');

        if(String.isBlank(accessToken)) {
            throw new LMSAuthException(
                'Access Token not found in LMS response.'
            );
        }

        return accessToken;
    }

    /**
     * Custom Exception
     */
    public class LMSAuthException extends Exception {
    }
}