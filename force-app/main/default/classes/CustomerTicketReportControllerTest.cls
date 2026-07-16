@isTest
public class CustomerTicketReportControllerTest {
    @isTest
    static void testGetCustomerTicketReport() {
        // 1. Create Partner Account
        Account partnerAcc = new Account(Name = 'Partner Test Acc');
        insert partnerAcc;
        
        // 2. Create End User Account
        Account endUserAcc = new Account(Name = 'End User Test Acc');
        insert endUserAcc;
        
        // 3. Create Contact for Partner Account
        Contact partnerContact = new Contact(
            LastName = 'PartnerContact',
            AccountId = partnerAcc.Id,
            Email = 'partner@example.com'
        );
        insert partnerContact;
        
        // 4. Create Partner Portal User
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Partner Community User' OR Name = 'Customer Community User' LIMIT 1];
        User partnerUser = new User(
            Alias = 'ptest',
            Email = 'partner@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            ContactId = partnerContact.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'partnertestuser_' + DateTime.now().getTime() + '@example.com'
        );
        insert partnerUser;
        
        // 5. Create Partner Enduser Relationship
        Partner_Enduser_Relationship__c relationship = new Partner_Enduser_Relationship__c(
            Partner_Account__c = partnerAcc.Id,
            End_User_Account__c = endUserAcc.Id
        );
        insert relationship;
        
        // 6. Create cases for the end user
        List<Case> cases = new List<Case>();
        cases.add(new Case(Subject = 'Test Case 1', Status = 'New', End_User__c = endUserAcc.Id, custom_category__c = 'Other'));
        cases.add(new Case(Subject = 'Test Case 2', Status = 'Open', End_User__c = endUserAcc.Id, custom_category__c = 'Other'));
        cases.add(new Case(Subject = 'Test Case 3', Status = 'Pending', End_User__c = endUserAcc.Id, custom_category__c = 'Other'));
        cases.add(new Case(Subject = 'Test Case 4', Status = 'Resolved', End_User__c = endUserAcc.Id, custom_category__c = 'Other', ContactId = partnerContact.Id, Cause_Code__c = 'Test Cause'));
        cases.add(new Case(Subject = 'Test Case 5', Status = 'Closed', End_User__c = endUserAcc.Id, custom_category__c = 'Other', ContactId = partnerContact.Id, Cause_Code__c = 'Test Cause'));
        insert cases;
        
        // Run test as the partner user
        System.runAs(partnerUser) {
            Test.startTest();
            List<CustomerTicketReportController.TicketWrapper> report = CustomerTicketReportController.getCustomerTicketReport(null, null);
            Test.stopTest();
            
            System.assertNotEquals(null, report, 'Report should not be null');
            System.assert(report.size() > 0, 'Report should contain data');
            
            CustomerTicketReportController.TicketWrapper customerData = report[0];
            System.assertEquals(1, customerData.newcase, 'Should have 1 new case');
            System.assertEquals(1, customerData.open, 'Should have 1 open case');
            System.assertEquals(1, customerData.pending, 'Should have 1 pending case');
            System.assertEquals(1, customerData.resolved, 'Should have 1 resolved case');
            System.assertEquals(1, customerData.closed, 'Should have 1 closed case');
            System.assertEquals(5, customerData.total, 'Should have 5 total cases');
        }
    }
}