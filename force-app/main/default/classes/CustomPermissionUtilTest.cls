@IsTest
public class CustomPermissionUtilTest {

    private static final String CUSTOM_PERMISSION_NAME = 'Revenue_cloud_user';
    private static final String PERMISSION_SET_API_NAME = 'Revenue_cloud_user';

    @IsTest
    static void testUserHasCustomPermission() {

        User u = TestDataFactory.createUser('user1@test.com');
        insert u; // ✅ MUST insert user

        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = :PERMISSION_SET_API_NAME
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = ps.Id
        );

        System.runAs(u) {
            Test.startTest();
            Boolean result = CustomPermissionUtil.hasCustomPermission();
            Test.stopTest();
            System.assertEquals(true, result);
        }
    }

    @IsTest
    static void testUserDoesNotHaveCustomPermission() {

        User u = TestDataFactory.createUser('user2@test.com');
        insert u; // ✅ MUST insert user

        System.runAs(u) {
            Test.startTest();
            Boolean result = CustomPermissionUtil.hasCustomPermission();
            Test.stopTest();
            System.assertEquals(false, result);
        }
    }
}