@isTest
public class LMSServerAPIServiceTest {
    private class LMSHttpMock implements HttpCalloutMock {
        private Boolean isSuccess;
        private Integer statusCode;
        private String responseBody;

        public LMSHttpMock(Boolean success, Integer code, String body) {
            this.isSuccess = success;
            this.statusCode = code;
            this.responseBody = body;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            String bodyStr = req.getBody();
            if (bodyStr != null && (bodyStr.contains('grant_type') || bodyStr.contains('client_credentials'))) {
                res.setStatusCode(200);
                res.setBody('{"accessToken":"mock_access_token_12345"}');
            } else {
                res.setStatusCode(statusCode);
                res.setBody(responseBody);
            }
            return res;
        }
    }

    @isTest
    static void testValidateSuccess() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(true, 200, '{"success":true}'));
        
        Test.startTest();
        Boolean result = LMSServerAPIService.validateMachineKey('valid_key');
        System.assertEquals(true, result, 'Should return true for valid key');
        Test.stopTest();
    }

    @isTest
    static void testValidateFailSuccessFalse() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(false, 200, '{"success":false, "message":"Invalid machine key format"}'));
        
        Test.startTest();
        try {
            LMSServerAPIService.validateMachineKey('invalid_key');
            System.assert(false, 'Should throw AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(true, 'AuraHandledException was thrown as expected');
        }
        Test.stopTest();
    }

    @isTest
    static void testValidateErrorStatus() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(false, 400, '{"error":"Bad Request"}'));
        
        Test.startTest();
        try {
            LMSServerAPIService.validateMachineKey('invalid_key');
            System.assert(false, 'Should throw AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(true, 'AuraHandledException was thrown as expected');
        }
        Test.stopTest();
    }
}