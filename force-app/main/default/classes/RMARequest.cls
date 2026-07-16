/**
 * RMARequest
 * ─────────────────────────────────────────────────────────────────────────────
 * Data transfer object passed from LWC → controller → RMAIntegrationService.
 *
 * Field names mirror RMA_Device_Detail__c where possible.
 * type_x uses the _x suffix because 'type' is a reserved Apex keyword.
 * ─────────────────────────────────────────────────────────────────────────────
 */
public with sharing class RMARequest {

    // ── CORE FIELDS (FROM LWC) ─────────────────────────────
    @AuraEnabled public String serialNumber  { get; set; }
    @AuraEnabled public String reason        { get; set; }
    @AuraEnabled public String originalOrder { get; set; }
    @AuraEnabled public String siteId        { get; set; }
    @AuraEnabled public Boolean underWarranty { get; set; }

    // ── CONTACT FIELDS (FROM LWC) ──────────────────────────
    @AuraEnabled public String erpContactId  { get; set; }
    @AuraEnabled public String firstName     { get; set; }
    @AuraEnabled public String lastName      { get; set; }
    @AuraEnabled public String initial       { get; set; }
    @AuraEnabled public String position      { get; set; }
    @AuraEnabled public String honorific     { get; set; }
    @AuraEnabled public String salutation    { get; set; }
    @AuraEnabled public String phone         { get; set; }
    @AuraEnabled public String fax           { get; set; }
    @AuraEnabled public String contactMobile         { get; set; }
    @AuraEnabled public String contactEmail           { get; set; }
    @AuraEnabled public String phoneExt      { get; set; }

    // ── SYSTEM FIELDS ──────────────────────────────────────
    @AuraEnabled public Id caseId { get; set; }
    @AuraEnabled public String rmaByBusinessCategory { get; set; }
    @AuraEnabled public String rmaCategory { get; set; }
    @AuraEnabled public String rmaDevicesSentTo { get; set; }
    @AuraEnabled public Datetime rmaInitiateDate { get; set; }
    @AuraEnabled public Decimal totalDevicesRma { get; set; }


    // ── Validation ───────────────────────────────────────────────────────────

    /**
     * Validates mandatory fields before making any callout.
     * Throws AuraHandledException so LWC receives a clean error message.
     */
    public void validate() {
        List<String> errors = new List<String>();

        if (String.isBlank(serialNumber))  errors.add('Serial Number is required.');
        if (String.isBlank(reason))        errors.add('Reason is required.');
        if (String.isBlank(originalOrder)) errors.add('Original Order could not be derived. Verify the Serial Number.');
        if (String.isBlank(siteId))        errors.add('Site ID could not be derived. Verify the Serial Number.');

        if (!errors.isEmpty()) {
            throw new AuraHandledException(String.join(errors, ' | '));
        }
    }
}