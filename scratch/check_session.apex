@isTest
public class TestSessionCheck {
    @isTest
    public static void testSession() {
        try {
            Map<String, String> sessionMap = Auth.SessionManagement.getCurrentSession();
            System.debug('Test context session map: ' + sessionMap);
        } catch(Exception e) {
            System.debug('Test context getCurrentSession error: ' + e.getMessage());
        }
    }
}
TestSessionCheck.testSession();
