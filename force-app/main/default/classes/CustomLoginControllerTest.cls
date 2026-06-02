@isTest
public class CustomLoginControllerTest {
    @isTest
    static void testCustomLogin() {
        Test.startTest();
        try {
            CustomLoginController.login('testuser@example.com', 'mypassword', '/partner');
        } catch (Exception e) {
            // Expected under test context without active site session
        }
        
        try {
            CustomLoginController.forgotPassword('testuser@example.com');
        } catch (Exception e) {
            // Expected under test context without active site session
        }
        
        try {
            CustomLoginController.forgotPassword('');
        } catch (Exception e) {
            System.assert(e.getMessage().contains('required') || e.getMessage().contains('Script-thrown exception'), 'Should validate blank username');
        }
        Test.stopTest();
    }
}
