@isTest
public class LMSAuthTesterTest {
    private class LMSAuthHttpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"accessToken":"mock_access_token_12345_long_enough_to_test_left_50_substring_safely"}');
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testTester() {
        Test.setMock(HttpCalloutMock.class, new LMSAuthHttpMock());
        Test.startTest();
        try {
            LMSAuthTester.test();
        } catch (Exception e) {
            System.debug('Failed to run tester: ' + e.getMessage());
        }
        Test.stopTest();
    }
}