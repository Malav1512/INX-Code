public without sharing class IPQTaskCreationQueueable implements Queueable {

    private Id quoteId;

    public IPQTaskCreationQueueable(Id quoteId) {
        this.quoteId = quoteId;
    }

    public void execute(QueueableContext context) {

        Quote q = [
            SELECT Id,Name , Technical_Sales_Owner__c
            FROM Quote
            WHERE Id = :quoteId
        ];

        if (q.Technical_Sales_Owner__c != null) {
            System.debug('Technical sales Owner' +q.Technical_Sales_Owner__c);
            date myDate = date.today();

            Task newTask = new Task(
                OwnerId = q.Technical_Sales_Owner__c,
                WhatId = q.Id,
                Subject = 'Scoping & Discovery',
                Status = 'Not Started',
                Priority = 'High',
                Description = 'IPQ is Approved, please take further action.',
                ActivityDate=myDate.addDays(2)
            );

            System.debug('Task ID' +newTask);
            insert newTask;
            System.debug('After Task Insert');
             // Send Notification
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle('Scope IPQ- '+q.Name);
            notification.setBody('The IPQ Approval has been completed for this Quote.');
            notification.setNotificationTypeId(
                [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'IPQ_approved_Notfication' LIMIT 1].Id
            );
            notification.setTargetId(newTask.Id);
            Set<String> userIds = new Set<String>{newTask.OwnerId};
            notification.send(userIds);
        }
    }
}