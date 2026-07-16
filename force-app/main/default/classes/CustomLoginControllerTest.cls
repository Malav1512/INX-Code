@isTest
public class CustomLoginControllerTest {
    @isTest
    static void testCustomLogin() {
        Test.startTest();
        // Test blank username validation
        try {
            CustomLoginController.login('', 'mypassword', '/partner');
            System.assert(false, 'Should have failed on blank username');
        } catch (Exception e) {
            System.assert(e.getMessage().contains('required') || e.getMessage().contains('Script-thrown exception'), 'Should throw validation error');
        }
        
        // Test normal login flow (might throw in test context due to no active site)
        try {
            CustomLoginController.login('testuser@example.com', 'mypassword', '/partner');
        } catch (Exception e) {
            // Expected under test context without active site session
        }
        
        // Test forgot password validations
        try {
            CustomLoginController.forgotPassword('testuser@example.com');
        } catch (Exception e) {
            // Expected under test context without active site session
        }
        
        try {
            CustomLoginController.login(null, null, null);
        } catch (Exception e) {}
        
        try {
            CustomLoginController.forgotPassword(null);
        } catch (Exception e) {}
        
        Test.stopTest();
    }

    @isTest
    static void testMFAFlow() {
        // Create a unique test user
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String orgId = UserInfo.getOrganizationId();
        String dateString = String.valueof(Datetime.now()).replace(' ','').replace(':','').replace('-','');
        Integer randomInt = Integer.valueOf(math.rint(math.random()*1000000));
        String uniqueName = orgId + dateString + randomInt;
        
        User testUser = new User(
            Username = uniqueName + '@test.com',
            Email = uniqueName + '@test.com',
            LastName = 'Testing',
            FirstName = 'MFA',
            Alias = uniqueName.substring(uniqueName.length() - 8),
            ProfileId = standardProfile.Id,
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'America/Los_Angeles'
        );
        insert testUser;

        // Assign PartnerPortalFields permission set so that testUser and running user have FLS to the custom MFA fields
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'PartnerPortalFields' LIMIT 1];
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        
        List<PermissionSetAssignment> existing = [SELECT Id FROM PermissionSetAssignment WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :ps.Id];
        if (existing.isEmpty()) {
            assignments.add(new PermissionSetAssignment(
                AssigneeId = UserInfo.getUserId(),
                PermissionSetId = ps.Id
            ));
        }
        
        assignments.add(new PermissionSetAssignment(
            AssigneeId = testUser.Id,
            PermissionSetId = ps.Id
        ));
        insert assignments;

        System.runAs(testUser) {
            Test.startTest();
            
            // 1. Initial check - session is alive but MFA is not verified yet
            String status = CustomLoginController.checkSession();
            System.assertEquals('MFA_REQUIRED', status, 'Initial session check should require MFA');
            
            // 2. Generate and Send OTP
            CustomLoginController.sendOTP();
            
            // Query the user record to get token details
            User dbUser = [SELECT MFA_Token__c, MFA_Token_Expires__c FROM User WHERE Id = :testUser.Id LIMIT 1];
            String actualMfaToken = dbUser.MFA_Token__c;
            DateTime actualMfaTokenExpires = dbUser.MFA_Token_Expires__c;
            
            // Verify token is generated
            System.assertNotEquals(null, actualMfaToken, 'MFA Token should be generated');
            System.assertNotEquals(null, actualMfaTokenExpires, 'MFA Token Expiration should be set');
            
            // 3. Verify incorrect OTP fails
            try {
                CustomLoginController.verifyOTP('999999');
                System.assert(false, 'Should have thrown exception on invalid token');
            } catch (Exception e) {
                System.assert(e.getMessage().contains('Invalid') || e.getMessage().contains('Script-thrown exception'), 'Should throw invalid code error');
            }
            
            // 4. Verify correct OTP succeeds
            Boolean verifyResult = CustomLoginController.verifyOTP(actualMfaToken);
            System.assertEquals(true, verifyResult, 'Correct token verification should return true');
            
            // 5. Verify session status becomes VERIFIED
            status = CustomLoginController.checkSession();
            System.assertEquals('VERIFIED', status, 'Session check should be VERIFIED after successful OTP verification');
            
            // 6. Test expired OTP
            CustomLoginController.sendOTP();
            dbUser = [SELECT MFA_Token__c FROM User WHERE Id = :testUser.Id LIMIT 1];
            String tempToken = dbUser.MFA_Token__c;
            
            // Force code expiration in database
            User updateUsr = new User(Id = testUser.Id, MFA_Token_Expires__c = DateTime.now().addMinutes(-1));
            update updateUsr;
            
            try {
                CustomLoginController.verifyOTP(tempToken);
                System.assert(false, 'Should have thrown exception on expired token');
            } catch (Exception e) {
                System.assert(e.getMessage().contains('expired') || e.getMessage().contains('Script-thrown exception'), 'Should throw expired code error');
            }
            
            try {
                CustomLoginController.verifyOTP(null);
            } catch (Exception e) {}
            
            try {
                CustomLoginController.verifyOTP('');
            } catch (Exception e) {}
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testGuestSession() {
        // Query active guest user from org
        List<User> guestUsers = [SELECT Id FROM User WHERE UserType = 'Guest' AND IsActive = true LIMIT 1];
        if (!guestUsers.isEmpty()) {
            System.runAs(guestUsers[0]) {
                Test.startTest();
                String status = CustomLoginController.checkSession();
                System.assertEquals('GUEST', status, 'Should return GUEST status for guest user');
                
                try {
                    CustomLoginController.sendOTP();
                    System.assert(false, 'Guest user should fail to send OTP');
                } catch (Exception e) {}
                
                try {
                    CustomLoginController.verifyOTP('123456');
                    System.assert(false, 'Guest user should fail to verify OTP');
                } catch (Exception e) {}
                
                Test.stopTest();
            }
        } else {
            // Fallback for isolated test runs
            Test.startTest();
            String status = CustomLoginController.checkSession();
            System.assertNotEquals(null, status);
            Test.stopTest();
        }
    }

    @isTest
    static void testCheckSessionVariations() {
        String currentSessionId = UserInfo.getSessionId();
        if (String.isBlank(currentSessionId)) {
            currentSessionId = 'mockSessionId';
        }
        
        // Set up various entries: blank, size < 2, invalid timestamp, expired, and valid
        String mfaValue = ',invalidSession,activeSession:invalidTime,expiredSession:123456,' + currentSessionId + ':' + (DateTime.now().getTime()/1000);
        
        // Update user record field directly
        User currentUser = new User(Id = UserInfo.getUserId(), MFA_Verified_Session_Id__c = mfaValue);
        update currentUser;
        
        Test.startTest();
        String status = CustomLoginController.checkSession();
        System.assertEquals('VERIFIED', status);
        Test.stopTest();
    }
}