@isTest
public class ContactTriggerTest {

    public class LMSMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"success": true, "accessToken": "mock_token", "data": {"LMS_EndUserId": "9999", "contacts": []}}');
            return res;
        }
    }

    @isTest
    static void testContactInsert() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account acc = new Account(Name = 'Account One', LMS_Status__c = 'Approved');
        insert acc;
        LMSEndUserHandler.isSyncing = false;

        Test.startTest();
        Contact con = new Contact(
            LastName = 'Contact InsertTest',
            AccountId = acc.Id,
            Email = 'testinsert@example.com',
            Phone = '1234567890'
        );
        insert con;
        Test.stopTest();

        System.assertNotEquals(null, con.Id, 'Contact should be successfully inserted');
    }

    @isTest
    static void testContactUpdate() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account acc1 = new Account(Name = 'Account One', LMS_Status__c = 'Approved');
        insert acc1;

        Contact con = new Contact(
            LastName = 'Contact UpdateTest',
            AccountId = acc1.Id,
            Email = 'testupdate@example.com',
            Phone = '1234567890'
        );
        insert con;
        LMSEndUserHandler.isSyncing = false;

        Test.startTest();
        con.FirstName = 'John';
        con.LastName = 'Doe';
        con.Email = 'john.doe@example.com';
        con.Phone = '0987654321';
        update con;
        Test.stopTest();

        System.assertNotEquals(null, con.Id, 'Contact should be successfully updated');
    }

    @isTest
    static void testContactDelete() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account acc = new Account(Name = 'Account One', LMS_Status__c = 'Approved');
        insert acc;

        Contact con = new Contact(
            LastName = 'Contact DeleteTest',
            AccountId = acc.Id,
            Email = 'testdelete@example.com',
            Phone = '1234567890'
        );
        insert con;
        LMSEndUserHandler.isSyncing = false;

        Test.startTest();
        delete con;
        Test.stopTest();

        List<Contact> remaining = [SELECT Id FROM Contact WHERE Id = :con.Id];
        System.assertEquals(0, remaining.size(), 'Contact should be deleted');
    }

    @isTest
    static void testContactUndelete() {
        Test.setMock(HttpCalloutMock.class, new LMSMock());

        LMSEndUserHandler.isSyncing = true;
        Account acc = new Account(Name = 'Account One', LMS_Status__c = 'Approved');
        insert acc;

        Contact con = new Contact(
            LastName = 'Contact UndeleteTest',
            AccountId = acc.Id,
            Email = 'testundelete@example.com',
            Phone = '1234567890'
        );
        insert con;
        delete con;
        LMSEndUserHandler.isSyncing = false;

        Test.startTest();
        undelete con;
        Test.stopTest();

        List<Contact> remaining = [SELECT Id FROM Contact WHERE Id = :con.Id];
        System.assertEquals(1, remaining.size(), 'Contact should be undeleted');
    }
}