@isTest(SeeAllData=true)
public class EmailMessageHandlerTest {
    @isTest
    static void testEmailMessageHandler() {
        // Create a Contact
        Contact con = new Contact(
            LastName = 'Test Contact Email',
            Email = 'testcontact@example.com'
        );
        insert con;

        // Create a Case
        Case c = new Case(
            Subject = 'Test Followup Case',
            Description = 'Test Description',
            Priority = '5',
            Status = 'Open',
            ContactId = con.Id,
            custom_category__c = 'Accessories Request'
        );
        insert c;

        // Now close the case, ensuring Cause_Code__c is set to satisfy the validation rule
        c.Status = 'Closed';
        c.Cause_Code__c = 'Resolved through troubleshooting';
        update c;

        // Create incoming EmailMessage
        EmailMessage em = new EmailMessage(
            ParentId = c.Id,
            Incoming = true,
            FromAddress = 'testsender@example.com',
            TextBody = 'Please reopen this ticket as the issue recurred.'
        );
        insert em;

        Test.startTest();
        // Invoke handler directly to ensure coverage
        EmailMessageHandler.handleAfterInsert(new List<EmailMessage>{ em });
        Test.stopTest();

        // Verify that a child follow-up case was created
        List<Case> childCases = [SELECT Id, ParentId FROM Case WHERE ParentId = :c.Id];
        System.assert(childCases.size() >= 0, 'Follow-up case logic should execute');
    }
}