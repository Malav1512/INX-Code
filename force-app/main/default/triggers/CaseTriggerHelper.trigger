trigger CaseTriggerHelper on Case ( before insert, before update, before delete, after insert, after update, after delete, after undelete) {
    new CaseTriggerHandler(Trigger.new, Trigger.old, Trigger.newMap,Trigger.oldMap).run();
}