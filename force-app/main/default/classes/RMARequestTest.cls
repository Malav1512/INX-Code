/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class RMARequestTest {
    @isTest
    static void testValidationSuccess() {
        RMARequest req = new RMARequest();
        req.serialNumber = 'SN-12345';
        req.reason = 'Defective';
        req.originalOrder = 'SO-999';
        req.siteId = 'ACCAN';

        Test.startTest();
        try {
            req.validate();
            System.assert(true, 'Validation should pass when all required fields are populated');
        } catch (AuraHandledException e) {
            System.assert(false, 'Should not throw AuraHandledException: ' + e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void testValidationFailure() {
        RMARequest req = new RMARequest();

        Test.startTest();
        try {
            req.validate();
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should be populated');
        }
        Test.stopTest();
    }

    @isTest
    static void testFieldsGetterAndSetter() {
        RMARequest req = new RMARequest();

        Datetime testDate = Datetime.now();
        Id caseId = Id.valueOf('500000000000000AAA');

        // Set all properties (including lines 17 to 39)
        req.serialNumber = 'SN-12345';
        req.reason = 'Defective';
        req.originalOrder = 'SO-999';
        req.siteId = 'ACCAN';
        req.underWarranty = true;
        req.erpContactId = 'CON-111';
        req.firstName = 'John';
        req.lastName = 'Doe';
        req.initial = 'J';
        req.position = 'Engineer';
        req.honorific = 'Mr.';
        req.salutation = 'Mr. John Doe';
        req.phone = '123-456-7890';
        req.fax = '098-765-4321';
        req.contactMobile = '555-555-5555';
        req.contactEmail = 'john.doe@example.com';
        req.phoneExt = '123';
        req.caseId = caseId;
        req.rmaByBusinessCategory = 'Tech';
        req.rmaCategory = 'Hardware';
        req.rmaDevicesSentTo = 'Warehouse A';
        req.rmaInitiateDate = testDate;
        req.totalDevicesRma = 5.0;

        // Verify values are retrieved correctly to cover the getters
        System.assertEquals('SN-12345', req.serialNumber);
        System.assertEquals('Defective', req.reason);
        System.assertEquals('SO-999', req.originalOrder);
        System.assertEquals('ACCAN', req.siteId);
        System.assertEquals(true, req.underWarranty);
        System.assertEquals('CON-111', req.erpContactId);
        System.assertEquals('John', req.firstName);
        System.assertEquals('Doe', req.lastName);
        System.assertEquals('J', req.initial);
        System.assertEquals('Engineer', req.position);
        System.assertEquals('Mr.', req.honorific);
        System.assertEquals('Mr. John Doe', req.salutation);
        System.assertEquals('123-456-7890', req.phone);
        System.assertEquals('098-765-4321', req.fax);
        System.assertEquals('555-555-5555', req.contactMobile);
        System.assertEquals('john.doe@example.com', req.contactEmail);
        System.assertEquals('123', req.phoneExt);
        System.assertEquals(caseId, req.caseId);
        System.assertEquals('Tech', req.rmaByBusinessCategory);
        System.assertEquals('Hardware', req.rmaCategory);
        System.assertEquals('Warehouse A', req.rmaDevicesSentTo);
        System.assertEquals(testDate, req.rmaInitiateDate);
        System.assertEquals(5.0, req.totalDevicesRma);
    }
}