@isTest
public with sharing class IPQTaskCreationQueueableTest {

    public IPQTaskCreationQueueableTest() {}

    @TestSetup
    static void setupData() {

        // Create Revenue Cloud data
        RevenueTestDataFactory.QuoteResults qr = RevenueTestDataFactory.setupRevenueTestData();

        // Create a User for Technical Sales Owner
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User u = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@test.com',
            Username = 'testuser' + System.currentTimeMillis() + '@test.com',
            Alias = 'tuser',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;

        // Assign Technical Sales Owner to Quote
        Quote q = [SELECT Id, Name FROM Quote WHERE Id = :qr.honeyQuoteId LIMIT 1];
        q.Technical_Sales_Owner__c = u.Id;
        update q;
    }

    @isTest
    static void testTaskCreation_Success() {

        Quote q = [
            SELECT Id, Name, Technical_Sales_Owner__c
            FROM Quote
            WHERE Technical_Sales_Owner__c != null
            LIMIT 1
        ];

        Test.startTest();
        System.enqueueJob(new IPQTaskCreationQueueable(q.Id));
        Test.stopTest();

        // Verify Task created
        List<Task> tasks = [
            SELECT Id, Subject, OwnerId, WhatId, Status, Priority
            FROM Task
            WHERE WhatId = :q.Id
        ];

        System.assertEquals(1, tasks.size(), 'Task should be created');

        Task t = tasks[0];

        System.assertEquals(q.Technical_Sales_Owner__c, t.OwnerId, 'Owner should match');
        System.assertEquals(q.Id, t.WhatId, 'WhatId should be Quote');
        System.assertEquals('Not Started', t.Status);
        System.assertEquals('High', t.Priority);
    }

    @isTest
    static void testNoTechnicalOwner_NoTaskCreated() {

        Quote q = [
            SELECT Id
            FROM Quote
            LIMIT 1
        ];

        // Remove owner
        q.Technical_Sales_Owner__c = null;
        update q;

        Test.startTest();
        System.enqueueJob(new IPQTaskCreationQueueable(q.Id));
        Test.stopTest();

        List<Task> tasks = [
            SELECT Id
            FROM Task
            WHERE WhatId = :q.Id
        ];

        System.assertEquals(0, tasks.size(),
            'No task should be created if Technical Owner is null');
    }
}