/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 05-05-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class RMADeviceDetailController {

    // ── Wrapper: order lookup result ──────────────────────────────────────────
    public class OrderDetails {
        @AuraEnabled public String  erpOrderId;
        @AuraEnabled public String  accountCid;
        @AuraEnabled public String  siteId;
        @AuraEnabled public String  orderId;
        @AuraEnabled public String  orderName;
        @AuraEnabled public String  caseId;
        @AuraEnabled public String  caseNumber;
        @AuraEnabled public Boolean underWarranty;
        @AuraEnabled public Boolean hasMixedWarranty;
        @AuraEnabled public List<SerialWarrantyInfo> warrantyDetails;
        @AuraEnabled public String  shippingDate;
        @AuraEnabled public String  warrantyDate;
    }

    public class SerialWarrantyInfo {

        @AuraEnabled public String serialNumber;
        @AuraEnabled public Date warrantyStartDate;
        @AuraEnabled public Date warrantyEndDate;
        @AuraEnabled public Boolean underWarranty;
    }

    // ── Wrapper: contact info ─────────────────────────────────────────────────
    public class ContactInfo {
        @AuraEnabled public String name;
        @AuraEnabled public String mobile;
        @AuraEnabled public String email;
        @AuraEnabled public String erpContactId;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        // ADD THESE:
        @AuraEnabled public String salutation;
        @AuraEnabled public String honorific;
        @AuraEnabled public String initial;
        @AuraEnabled public String position;
        @AuraEnabled public String phone;
        @AuraEnabled public String phoneExt;
        @AuraEnabled public String fax;
    }

    public class CaseLookupWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String caseNumber;
        @AuraEnabled public String subject;
        @AuraEnabled public String status;

        public CaseLookupWrapper(
            String id,
            String caseNumber,
            String subject,
            String status
        ){
            this.id = id;
            this.caseNumber = caseNumber;
            this.subject = subject;
            this.status = status;
        }
    }

    // ── Lookup order details from serial numbers ──────────────────────────────
    @AuraEnabled
    public static OrderDetails getOrderDetailsBySerialNumbers(
        List<String> serialNumbers,
        String caseId,
        Boolean underWarrantySelection
    ) {
        if (serialNumbers == null || serialNumbers.isEmpty()) {
            throw new AuraHandledException('Please provide at least one serial number.');
        }

        List<String> cleanedSerials = new List<String>();
        Set<String> uniqueSerials = new Set<String>();
        for (String s : serialNumbers) {
            if (String.isNotBlank(s)) {
                String trimmed = s.trim();
                String upper = trimmed.toUpperCase();
                if (uniqueSerials.contains(upper)) {
                    throw new AuraHandledException('Duplicate serial numbers are not allowed: ' + trimmed);
                }
                uniqueSerials.add(upper);
                cleanedSerials.add(trimmed);
            }
        }

        if (cleanedSerials.isEmpty()) {
            throw new AuraHandledException('Serial numbers cannot be empty.');
        }

        List<Asset_Line_Item__c> lineItems = [
            SELECT  Id,
                    SerialNumber__c,
                    Warranty_Start_Date__c,
                    Warranty_End_Date__c,
                    Order__c,
                    Order__r.Name,
                    Order__r.ERP_Order_ID__c,
                    Order__r.Account_CID__c,
                    Order__r.Site_ID__c,
                    Order__r.Desired_Ship_Date__c,
                    Recalled__c,
                    Reason__c
            FROM    Asset_Line_Item__c
            WHERE   SerialNumber__c IN :cleanedSerials
        ];

        if (lineItems.isEmpty()) {
            throw new AuraHandledException(
                'No records found for serial number(s): '
                + String.join(cleanedSerials, ', ')
            );
        }

        // Validate all serials found
        Set<String> foundSerials = new Set<String>();
        for (Asset_Line_Item__c ali : lineItems) {
            foundSerials.add(ali.SerialNumber__c);
        }

        List<String> notFound = new List<String>();
        for (String s : cleanedSerials) {
            if (!foundSerials.contains(s)) notFound.add(s);
        }

        if (!notFound.isEmpty()) {
            throw new AuraHandledException(
                'Serial number(s) not found: ' + String.join(notFound, ', ')
            );
        }

        // Group by Serial Number and check for active duplicates
        Map<String, List<Asset_Line_Item__c>> serialToAlis = new Map<String, List<Asset_Line_Item__c>>();
        for (Asset_Line_Item__c ali : lineItems) {
            if (!serialToAlis.containsKey(ali.SerialNumber__c)) {
                serialToAlis.put(ali.SerialNumber__c, new List<Asset_Line_Item__c>());
            }
            serialToAlis.get(ali.SerialNumber__c).add(ali);
        }

        List<Asset_Line_Item__c> validLineItems = new List<Asset_Line_Item__c>();

        for (String serial : cleanedSerials) {
            List<Asset_Line_Item__c> alisForSerial = serialToAlis.get(serial);
            List<Asset_Line_Item__c> activeAlis = new List<Asset_Line_Item__c>();
            
            for (Asset_Line_Item__c ali : alisForSerial) {
                if (ali.Recalled__c == true && ali.Reason__c == 'Return to Credit') {
                    continue;
                }
                activeAlis.add(ali);
            }

            if (activeAlis.size() > 1) {
                List<String> soNumbers = new List<String>();
                for (Asset_Line_Item__c ali : activeAlis) {
                    if (ali.Order__r != null && String.isNotBlank(ali.Order__r.ERP_Order_ID__c)) {
                        soNumbers.add(ali.Order__r.ERP_Order_ID__c);
                    } else if (ali.Order__r != null && String.isNotBlank(ali.Order__r.Name)) {
                        soNumbers.add(ali.Order__r.Name);
                    }
                }
                throw new AuraHandledException(
                    'Serial number ' + serial + ' has duplicate active Asset Line Item records in system under these SO numbers: ' + String.join(soNumbers, ', ')
                );
            } else if (activeAlis.isEmpty()) {
                throw new AuraHandledException(
                    'No active Asset Line Item found for serial number: ' + serial + ' (all matching records have been recalled).'
                );
            } else {
                validLineItems.add(activeAlis[0]);
            }
        }

        // Validate all belong to same Order using validLineItems
        Set<Id> distinctOrders = new Set<Id>();
        for (Asset_Line_Item__c ali : validLineItems) {
            if (ali.Order__c == null) {
                throw new AuraHandledException(
                    'Serial ' + ali.SerialNumber__c + ' has no linked Order.'
                );
            }
            distinctOrders.add(ali.Order__c);
        }

        if (distinctOrders.size() > 1) {
            throw new AuraHandledException(
                'All serial numbers must belong to the same Order.'
            );
        }

        // Build response from validLineItems
        Asset_Line_Item__c first = validLineItems[0];
        OrderDetails details     = new OrderDetails();
        details.orderId          = first.Order__c;
        details.orderName        = first.Order__r?.Name;
        details.erpOrderId       = first.Order__r?.ERP_Order_ID__c;
        details.accountCid       = first.Order__r?.Account_CID__c;
        details.siteId           = first.Order__r?.Site_ID__c;
        details.shippingDate     = first.Order__r?.Desired_Ship_Date__c != null ? String.valueOf(first.Order__r.Desired_Ship_Date__c) : null;
        details.warrantyDate     = first.Warranty_End_Date__c != null ? String.valueOf(first.Warranty_End_Date__c) : null;

        Date today = Date.today();

        details.warrantyDetails = new List<SerialWarrantyInfo>();

        Boolean allUnderWarranty = true;
        Boolean anyUnderWarranty = false;
        Boolean anyOutOfWarranty = false;

        for (Asset_Line_Item__c ali : validLineItems) {

            Boolean covered = false;

            if (
                ali.Warranty_Start_Date__c != null &&
                ali.Warranty_End_Date__c != null &&
                today >= ali.Warranty_Start_Date__c &&
                today <= ali.Warranty_End_Date__c
            ) {
                covered = true;
            }

            if (covered) {
                anyUnderWarranty = true;
            } else {
                anyOutOfWarranty = true;
                allUnderWarranty = false;
            }

            // ── Build warranty table row ──

            SerialWarrantyInfo info = new SerialWarrantyInfo();

            info.serialNumber      = ali.SerialNumber__c;
            info.warrantyStartDate = ali.Warranty_Start_Date__c;
            info.warrantyEndDate   = ali.Warranty_End_Date__c;
            info.underWarranty     = covered;

            details.warrantyDetails.add(info);
        }

        details.underWarranty = allUnderWarranty;
        details.hasMixedWarranty = anyUnderWarranty && anyOutOfWarranty;

        // Case context
        if (String.isNotBlank(caseId)) {
            List<Case> cases = [
                SELECT Id, CaseNumber
                FROM Case WHERE Id = :caseId LIMIT 1
            ];
            if (!cases.isEmpty()) {
                details.caseId     = cases[0].Id;
                details.caseNumber = cases[0].CaseNumber;
            }
        }

        return details;
    }

    // ── Get ContactId from a Case — used when Case selected from list view ────
@AuraEnabled
public static Id getCaseContactId(Id caseId) {
    if (caseId == null) return null;

    List<Case> cases = [
        SELECT ContactId
        FROM   Case
        WHERE  Id = :caseId
        LIMIT  1
    ];

    if (cases.isEmpty() || cases[0].ContactId == null) return null;

    return cases[0].ContactId;
}

    // ── Get contact details — called from LWC ─────────────────────────────────
    @AuraEnabled
    public static ContactInfo getContactDetails(Id contactId) {
        if (contactId == null) return null;

        List<Contact> contacts = [
            SELECT Name, MobilePhone, Email,
                ERP_Contact_ID__c, FirstName, LastName,
                Salutation,Title, Phone, Fax
            FROM   Contact
            WHERE  Id = :contactId
            LIMIT  1
        ];

         if (contacts.isEmpty()) return null;
        Contact c         = contacts[0];
        ContactInfo info  = new ContactInfo();
        info.name         = c.Name;
        info.mobile       = c.MobilePhone;
        info.email        = c.Email;
        info.erpContactId = c.ERP_Contact_ID__c;
        info.firstName    = c.FirstName;
        info.lastName     = c.LastName;
        // ADD THESE:
        info.salutation   = c.Salutation;
        info.honorific    = c.Salutation;
        info.initial      = c.Salutation;
        info.position     = c.Title;
        info.phone        = c.Phone;
        info.phoneExt     = c.Phone;
        info.fax          = c.Fax;
        return info;
    }

    // ── Create RMA record (mock — replace with ERP call later) ────────────────
    @AuraEnabled
    public static Id createRMARecord(String fieldsJson) {

        // Simulate processing delay (remove in production)
        Long start = System.now().getTime();
        while (System.now().getTime() - start < 1500) {
            // 1.5 second delay
        }

        // Parse incoming fields
        Map<String, Object> fieldMap =
            (Map<String, Object>) JSON.deserializeUntyped(fieldsJson);

        // Build RMA record from passed-in fields
        RMA_Device_Detail__c rma = new RMA_Device_Detail__c();

        for (String key : fieldMap.keySet()) {
            Object val = fieldMap.get(key);
            if (val == null) continue;

            try {
                rma.put(key, val);
            } catch (Exception e) {
                System.debug('Skipping field ' + key + ': ' + e.getMessage());
            }
        }

        // Set a mock RMA Number (in real flow, this comes from ERP API)
        // rma.RMA_Number__c = 'RMA-' + String.valueOf(Datetime.now().getTime());

        insert rma;
        return rma.Id;
    }

    @AuraEnabled(cacheable=true)
    public static List<CaseLookupWrapper> searchCases(String searchTerm) {

        List<CaseLookupWrapper> results = new List<CaseLookupWrapper>();

        for(Case c : [
            SELECT Id, CaseNumber, Subject, Status
            FROM Case
            WHERE Status IN ('New','Working')
            AND CaseNumber LIKE :('%' + searchTerm + '%')
            LIMIT 20
        ]){
            results.add(new CaseLookupWrapper(
                c.Id,
                c.CaseNumber,
                c.Subject,
                c.Status
            ));
        }

        return results;
    }
}