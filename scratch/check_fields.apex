Map<String, Schema.SObjectField> fields = Schema.SObjectType.User.fields.getMap();
System.debug('MFA_Verified_Session_Id__c exists: ' + fields.containsKey('mfa_verified_session_id__c'));
System.debug('MFA_Token__c exists: ' + fields.containsKey('mfa_token__c'));
System.debug('MFA_Token_Expires__c exists: ' + fields.containsKey('mfa_token_expires__c'));
for (String fieldName : fields.keySet()) {
    if (fieldName.contains('mfa')) {
        System.debug('Found field: ' + fieldName);
    }
}
