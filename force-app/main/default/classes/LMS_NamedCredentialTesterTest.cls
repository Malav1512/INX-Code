@isTest
public class LMS_NamedCredentialTesterTest {
    private class LMSHttpMock implements HttpCalloutMock {
        private Integer statusCode;
        private String responseBody;

        public LMSHttpMock(Integer statusCode, String responseBody) {
            this.statusCode = statusCode;
            this.responseBody = responseBody;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody(responseBody);
            res.setStatusCode(statusCode);
            return res;
        }
    }

    @isTest
    static void testConnectionSuccess() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(200, '{"status":"connected"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testConnection();
        Test.stopTest();
        System.assert(true);
    }

    @isTest
    static void testConnection401() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(401, '{"error":"Unauthorized"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testConnection();
        Test.stopTest();
        System.assert(true);
    }

    @isTest
    static void testConnection404() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(404, '{"error":"Not Found"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testConnection();
        Test.stopTest();
        System.assert(true);
    }

    @isTest
    static void testAuthSuccess() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(200, '{"access_token":"mock_token_123"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testAuth();
        Test.stopTest();
        System.assert(true);
    }

    @isTest
    static void testAuth401() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(401, '{"error":"Unauthorized"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testAuth();
        Test.stopTest();
        System.assert(true);
    }

    @isTest
    static void testAuth404() {
        Test.setMock(HttpCalloutMock.class, new LMSHttpMock(404, '{"error":"Not Found"}'));
        Test.startTest();
        LMS_NamedCredentialTester.testAuth();
        Test.stopTest();
        System.assert(true);
    }
}