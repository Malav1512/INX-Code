/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-02-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
trigger RMADeviceDetailTrigger on RMA_Device_Detail__c (
    before insert,
    before update,
    after insert,
    after update,
    after delete,
    after undelete
) {

    // ══════════════════════════════════════════════════════════════════════════
    // BYPASS CHECK — Kill switch via Custom Setting (List type)
    // If checked, skip all trigger logic entirely.
    // ══════════════════════════════════════════════════════════════════════════
    Trigger_Setting__c bypassSetting = Trigger_Setting__c.getValues('Trigger Bypass');
    if (bypassSetting != null && bypassSetting.Bypass_RMA_Trigger__c) {
        return;
    }
    System.debug('trigger not bypassed');
    if (Trigger.isBefore) {
        if (Trigger.isInsert || Trigger.isUpdate) {
            RMADeviceDetailHandler.setOriginFlag(Trigger.new);
        }
    }
    // ══════════════════════════════════════════════════════════════════════════
    // REQUIREMENT 1 — Edit Restriction (ERP lock)
    // Fires BEFORE UPDATE so we can block the DML before it reaches the DB.
    // ══════════════════════════════════════════════════════════════════════════
    // if (Trigger.isBefore && Trigger.isUpdate) {
    //     for (RMA_Device_Detail__c rma : Trigger.new) {
    //         RMA_Device_Detail__c oldRma = Trigger.oldMap.get(rma.Id);
    //         // Only restrict records already processed by ERP
    //         if (oldRma.ERP_Processed__c != true) {
    //             continue;
    //         }
    //         if (RMA_EditRestrictionHelper.isUIEdit()) {
    //             rma.addError(
    //                 'This RMA record has been processed by the ERP system and is locked. ' +
    //                 'Manual edits are not permitted.'
    //             );
    //         }
    //     }
    // }
    // ══════════════════════════════════════════════════════════════════════════
    // REQUIREMENT 2 — Sync RMA IDs to parent Case (RMA_Number__c)
    // Fires AFTER all DML events so the DB reflects the final state before
    // we re-query to rebuild the comma-separated list.
    // ══════════════════════════════════════════════════════════════════════════
    if (Trigger.isAfter) {
        if (Trigger.isInsert || Trigger.isUpdate) {
            RMADeviceDetailHandler.handleAssetRecallUpdate(Trigger.new, Trigger.oldMap);
        }
        // Skip trigger sync when integration already handled it
        if (RMAContext.bypassCaseRMASync) {
            return;
        }
        if (Trigger.isInsert) {
            // newList = inserted records, oldList = null
            RMADeviceDetailHandler.syncRMANumbersToCase(Trigger.new, null);
        }
        else if (Trigger.isUpdate) {
            // Both lists available — captures re-parenting (Case__c changed)
            RMADeviceDetailHandler.syncRMANumbersToCase(Trigger.new, Trigger.old);
        }
        else if (Trigger.isDelete) {
            // newList = null on delete, oldList = deleted records
            RMADeviceDetailHandler.syncRMANumbersToCase(null, Trigger.old);
        }
        else if (Trigger.isUndelete) {
            // newList = restored records, oldList = null
            RMADeviceDetailHandler.syncRMANumbersToCase(Trigger.new, null);
        }
    }
}