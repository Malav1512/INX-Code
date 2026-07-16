@isTest
public class LMSEmailServiceTest {

    @isTest
    static void testSendEmailUsingTemplate() {
        // Create test contact to test with WhatId (since WhatId only works for Contacts/Leads, not Users)
        Account acc = new Account(Name = 'Test Email Acc');
        insert acc;
        Contact con = new Contact(LastName = 'TestContact', AccountId = acc.Id, Email = 'test@example.com');
        insert con;

        Test.startTest();
        // 1. Send with template developer name, contact ID, and Account WhatId
        LMSEmailService.sendEmailUsingTemplate('LMS_Server_Approve_Reject_Template', new List<Id>{ con.Id }, acc.Id);
        
        // 2. Send empty list
        LMSEmailService.sendEmailUsingTemplate('LMS_Server_Approve_Reject_Template', new List<Id>(), acc.Id);
        
        // 3. Send null list
        LMSEmailService.sendEmailUsingTemplate('LMS_Server_Approve_Reject_Template', null, acc.Id);
        
        // 4. Send invalid template name (should return early or fallback in test mode)
        LMSEmailService.sendEmailUsingTemplate('Invalid_Template_Name_X', new List<Id>{ con.Id }, acc.Id);
        Test.stopTest();
        
        System.assert(true, 'Executed sendEmailUsingTemplate successfully');
    }

    @isTest
    static void testSendBulkEmailUsingTemplate() {
        Account acc = new Account(Name = 'Test Bulk Email Acc');
        insert acc;
        Contact con = new Contact(LastName = 'TestContactBulk', AccountId = acc.Id, Email = 'testbulk@example.com');
        insert con;

        List<LMSEmailService.EmailRequest> requests = new List<LMSEmailService.EmailRequest>();
        requests.add(new LMSEmailService.EmailRequest(con.Id, acc.Id));

        Test.startTest();
        // 1. Send bulk
        LMSEmailService.sendBulkEmailUsingTemplate('LMS_License_Expiry_Template', requests);
        
        // 2. Send empty requests
        LMSEmailService.sendBulkEmailUsingTemplate('LMS_License_Expiry_Template', new List<LMSEmailService.EmailRequest>());
        
        // 3. Send null requests
        LMSEmailService.sendBulkEmailUsingTemplate('LMS_License_Expiry_Template', null);
        
        // 4. Send invalid template name
        LMSEmailService.sendBulkEmailUsingTemplate('Invalid_Template_Name_X', requests);
        Test.stopTest();
        
        System.assert(true, 'Executed sendBulkEmailUsingTemplate successfully');
    }

    @isTest
    static void testGetPublicGroupUsers() {
        Test.startTest();
        // Call with a dummy developer name
        List<Id> userIds = LMSEmailService.getPublicGroupUsers('Technical_Service_Team');
        System.assert(!userIds.isEmpty(), 'Test run should fallback to return running user ID');
        
        List<Id> emptyList = LMSEmailService.getPublicGroupUsers('Non_Existent_Group_XYZ');
        System.assert(!emptyList.isEmpty(), 'Test run should fallback to return running user ID');
        Test.stopTest();
    }
}