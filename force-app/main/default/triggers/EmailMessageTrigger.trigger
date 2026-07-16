/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : EmailMessageTrigger
 * Author          : khumans singh
 * Created Date    : Feb 6, 2026
 * Last Modified By: khuman singh
 * Last Modified On: Feb 6, 2026
 * Description     : creating the case and attaching the email message to the newly created case when the original case related to email message is closed
 * Note : implement proper trigger framework if needing to add any new method in this trigger 
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 6, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
trigger EmailMessageTrigger on EmailMessage (after insert) {
    Trigger_Control__mdt TriggerConfig =Trigger_Control__mdt.getInstance('Default');
    if(!TriggerConfig.isEmailMessageTriggerActive__c){
        System.debug('### EmailMessageTrigger DISABLED via Custom Metadata');
        return;
    }
    System.debug('### EmailMessageTrigger ENABLED');
    EmailMessageHandler.handleAfterInsert(Trigger.new);
}