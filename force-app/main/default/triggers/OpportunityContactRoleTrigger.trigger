trigger OpportunityContactRoleTrigger on OpportunityContactRole (after insert, after update) {
    Set<Id> contactIds = new Set<Id>();

    if (Trigger.isInsert) {
        for (OpportunityContactRole ocr : Trigger.new) {
            if (ocr.ContactId != null) {
                contactIds.add(ocr.ContactId);
            }
        }
    } else if (Trigger.isUpdate) {
        for (OpportunityContactRole ocr : Trigger.new) {
            OpportunityContactRole oldOcr = Trigger.oldMap.get(ocr.Id);
            if (ocr.ContactId != null && ocr.ContactId != oldOcr.ContactId) {
                contactIds.add(ocr.ContactId);
            }
        }
    }

    if (!contactIds.isEmpty()) {
        ContactReferenceHelper.activateContacts(contactIds);
    }
}