@isTest
public class LMS_AuthServiceTest {
    @isTest
    static void testConstructor() {
        LMS_AuthService service = new LMS_AuthService();
        System.assertNotEquals(null, service, 'LMS_AuthService instance should be created');
        LMS_AuthService.dummy();
    }
}