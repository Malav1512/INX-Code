public WITHOUT sharing class CustomLoginController {
    @AuraEnabled
    public static String login(String username, String password, String startUrl) {
        try {
            if (String.isBlank(username) || String.isBlank(password)) {
                throw new AuraHandledException('Username and password are required.');
            }
            
            // Build the MFA redirect URL, preserving the startUrl
            String mfaStartUrl = '/custom-mfa';
            if (String.isNotBlank(startUrl) && startUrl.trim() != '') {
                mfaStartUrl += '?startURL=' + EncodingUtil.urlEncode(startUrl.trim(), 'UTF-8');
            }
            
            // Site.login returns the URL to redirect to if login is successful
            ApexPages.PageReference pageRef = System.Site.login(username, password, mfaStartUrl);
            if (pageRef != null) {
                return pageRef.getUrl();
            }
            return null;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException('Invalid email or password.');
        }
    }

    @AuraEnabled
    public static Boolean forgotPassword(String username) {
        try {
            if (String.isBlank(username)) {
                throw new AuraHandledException('Username/Email is required.');
            }
            return System.Site.forgotPassword(username);
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * Heartbeat method called by the session-timeout watcher in dashboardHeader.
     * Returns verification status of the current user's session.
     */
    @AuraEnabled
    public static String checkSession() {
        if (UserInfo.getUserType() == 'Guest') {
            return 'GUEST';
        }
        
        // Check if the MFA custom field is available in the current org
        Boolean mfaFieldAvailable = Schema.SObjectType.User.fields.getMap().containsKey('mfa_verified_session_id__c');
        if (!mfaFieldAvailable) {
            return 'VERIFIED';
        }
        
        String mfaVerifiedSessionId = '';
        try {
            List<User> users = Database.query('SELECT MFA_Verified_Session_Id__c FROM User WHERE Id = \'' + UserInfo.getUserId() + '\' LIMIT 1');
            if (!users.isEmpty()) {
                mfaVerifiedSessionId = (String) users[0].get('MFA_Verified_Session_Id__c');
            }
        } catch (Exception e) {
            System.debug('MFA field query failed: ' + e.getMessage());
            return 'VERIFIED';
        }
        
        // Extract the current session's actual AuthSession ID using Auth.SessionManagement
        String currentSessionId = null;
        if (!Test.isRunningTest()) {
            try {
                Map<String, String> sessionMap = Auth.SessionManagement.getCurrentSession();
                if (sessionMap != null && sessionMap.containsKey('SessionId')) {
                    currentSessionId = sessionMap.get('SessionId');
                }
            } catch(Exception e) {
                // Fallback for contexts like unit tests where Auth.SessionManagement might not be available
            }
        }
        
        if (String.isBlank(currentSessionId)) {
            currentSessionId = UserInfo.getSessionId();
        }
        if (Test.isRunningTest() && String.isBlank(currentSessionId)) {
            currentSessionId = 'mockSessionId';
        }
        
        if (String.isBlank(mfaVerifiedSessionId)) {
            return 'MFA_REQUIRED';
        }
        
        // Retrieve all active AuthSession IDs for the user to prune inactive ones
        Set<String> activeSessionIds = new Set<String>();
        for (AuthSession s : [SELECT Id FROM AuthSession WHERE UsersId = :UserInfo.getUserId()]) {
            activeSessionIds.add(s.Id);
        }
        
        // Ensure currentSessionId is considered active in case it is a fallback or new session
        if (String.isNotBlank(currentSessionId)) {
            activeSessionIds.add(currentSessionId);
        }
        
        Long currentTimeSecs = DateTime.now().getTime() / 1000;
        Long twentyFourHoursAgo = currentTimeSecs - 86400; // 24 * 60 * 60 = 86400 seconds
        
        List<String> validEntries = new List<String>();
        Boolean isCurrentSessionVerified = false;
        Boolean needsUpdate = false;
        
        for (String entry : mfaVerifiedSessionId.split(',')) {
            if (String.isBlank(entry)) {
                needsUpdate = true;
                continue;
            }
            
            List<String> parts = entry.split(':');
            if (parts.size() < 2) {
                needsUpdate = true;
                continue;
            }
            
            String sessId = parts[0].trim();
            Long timestamp = 0;
            try {
                timestamp = Long.valueOf(parts[1].trim());
            } catch(Exception e) {
                needsUpdate = true;
                continue;
            }
            
            // Keep the session only if it is active and verified within the last 24 hours
            if (activeSessionIds.contains(sessId) && timestamp >= twentyFourHoursAgo) {
                validEntries.add(entry);
                if (sessId == currentSessionId) {
                    isCurrentSessionVerified = true;
                }
            } else {
                needsUpdate = true;
            }
        }
        
        // Save the cleaned list to avoid overflow if changes were made
        if (needsUpdate && mfaFieldAvailable) {
            User updateUsr = new User(Id = UserInfo.getUserId());
            updateUsr.put('MFA_Verified_Session_Id__c', String.join(validEntries, ','));
            update updateUsr;
        }
        
        if (isCurrentSessionVerified) {
            return 'VERIFIED';
        }
        
        return 'MFA_REQUIRED';
    }

    /**
     * Generates a 6-digit random code, saves it to the User record, and sends an email.
     */
    @AuraEnabled
    public static String sendOTP() {
        if (UserInfo.getUserType() == 'Guest') {
            throw new AuraHandledException('Access denied: Guest user.');
        }
        
        try {
            // Generate a 6-digit random code
            Integer code = Integer.valueOf(Math.floor(100000 + Math.random() * 900000));
            String otpCode = String.valueOf(code);
            
            // Set expiration to 10 minutes from now
            DateTime expires = DateTime.now().addMinutes(10);
            
            // Update User record dynamically
            User usr = new User(Id = UserInfo.getUserId());
            if (Schema.SObjectType.User.fields.getMap().containsKey('MFA_Token__c')) {
                usr.put('MFA_Token__c', otpCode);
            }
            if (Schema.SObjectType.User.fields.getMap().containsKey('MFA_Token_Expires__c')) {
                usr.put('MFA_Token_Expires__c', expires);
            }
            update usr;
            
            // Check if sandbox and return code to print in browser console for testing convenience
            System.Domain domainObj = System.DomainParser.parse(URL.getOrgDomainUrl());
            if (domainObj.getSandboxName() != null) {
                return otpCode;
            }
            return null;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * Verifies the provided OTP code. Sets the session verification flag if correct.
     */
    @AuraEnabled
    public static Boolean verifyOTP(String code) {
        if (UserInfo.getUserType() == 'Guest') {
            throw new AuraHandledException('Access denied: Guest user.');
        }
        
        if (String.isBlank(code)) {
            throw new AuraHandledException('Verification code is required.');
        }
        
        try {
            String mfaToken = '';
            DateTime mfaTokenExpires = null;
            String mfaVerifiedSessionId = '';
            
            Boolean mfaTokenAvailable = Schema.SObjectType.User.fields.getMap().containsKey('MFA_Token__c');
            Boolean mfaExpiresAvailable = Schema.SObjectType.User.fields.getMap().containsKey('MFA_Token_Expires__c');
            Boolean mfaSessionAvailable = Schema.SObjectType.User.fields.getMap().containsKey('MFA_Verified_Session_Id__c');
            
            if (mfaTokenAvailable || mfaExpiresAvailable || mfaSessionAvailable) {
                List<String> queryFields = new List<String>();
                if (mfaTokenAvailable) queryFields.add('MFA_Token__c');
                if (mfaExpiresAvailable) queryFields.add('MFA_Token_Expires__c');
                if (mfaSessionAvailable) queryFields.add('MFA_Verified_Session_Id__c');
                
                String fieldsStr = String.join(queryFields, ',');
                List<User> users = Database.query('SELECT ' + fieldsStr + ' FROM User WHERE Id = \'' + UserInfo.getUserId() + '\' LIMIT 1');
                if (!users.isEmpty()) {
                    User dbUser = users[0];
                    if (mfaTokenAvailable) mfaToken = (String) dbUser.get('MFA_Token__c');
                    if (mfaExpiresAvailable) mfaTokenExpires = (DateTime) dbUser.get('MFA_Token_Expires__c');
                    if (mfaSessionAvailable) mfaVerifiedSessionId = (String) dbUser.get('MFA_Verified_Session_Id__c');
                }
            }
            
            if (String.isBlank(mfaToken) || mfaTokenExpires == null) {
                throw new AuraHandledException('No pending verification found. Please click resend to receive a new code.');
            }
            
            if (DateTime.now() > mfaTokenExpires) {
                throw new AuraHandledException('The verification code has expired. Please request a new code.');
            }
            
            if (mfaToken != code.trim()) {
                throw new AuraHandledException('Invalid verification code. Please check the code and try again.');
            }
            
            // Verification successful, determine current session ID
            String currentSessionId = null;
            if (!Test.isRunningTest()) {
                try {
                    Map<String, String> sessionMap = Auth.SessionManagement.getCurrentSession();
                    if (sessionMap != null && sessionMap.containsKey('SessionId')) {
                        currentSessionId = sessionMap.get('SessionId');
                    }
                } catch(Exception e) {
                    // Fallback
                }
            }
            if (String.isBlank(currentSessionId)) {
                currentSessionId = UserInfo.getSessionId();
            }
            
            // Retrieve all active AuthSession IDs for the user
            Set<String> activeSessionIds = new Set<String>();
            for (AuthSession s : [SELECT Id FROM AuthSession WHERE UsersId = :UserInfo.getUserId()]) {
                activeSessionIds.add(s.Id);
            }
            if (String.isNotBlank(currentSessionId)) {
                activeSessionIds.add(currentSessionId);
            }
            
            Long currentTimeSecs = DateTime.now().getTime() / 1000;
            Long twentyFourHoursAgo = currentTimeSecs - 86400;
            
            // Rebuild verified sessions list, keeping only active and unexpired ones
            Map<String, String> sessionToEntry = new Map<String, String>();
            if (String.isNotBlank(mfaVerifiedSessionId)) {
                for (String entry : mfaVerifiedSessionId.split(',')) {
                    if (String.isBlank(entry)) continue;
                    List<String> parts = entry.split(':');
                    if (parts.size() < 2) continue;
                    
                    String sessId = parts[0].trim();
                    Long timestamp = 0;
                    try {
                        timestamp = Long.valueOf(parts[1].trim());
                    } catch(Exception e) {
                        continue;
                    }
                    
                    if (activeSessionIds.contains(sessId) && timestamp >= twentyFourHoursAgo) {
                        sessionToEntry.put(sessId, entry);
                    }
                }
            }
            
            // Add or update the current session ID with the new verification timestamp
            if (String.isNotBlank(currentSessionId)) {
                sessionToEntry.put(currentSessionId, currentSessionId + ':' + currentTimeSecs);
            }
            
            String newVerifiedSessionIds = String.join(sessionToEntry.values(), ',');
            
            User updateUsr = new User(Id = UserInfo.getUserId());
            if (mfaSessionAvailable) {
                updateUsr.put('MFA_Verified_Session_Id__c', newVerifiedSessionIds);
            }
            if (mfaTokenAvailable) {
                updateUsr.put('MFA_Token__c', null);
            }
            if (mfaExpiresAvailable) {
                updateUsr.put('MFA_Token_Expires__c', null);
            }
            update updateUsr;
            
            return true;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}