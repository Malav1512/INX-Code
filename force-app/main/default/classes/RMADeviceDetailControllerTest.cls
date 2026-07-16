/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 06-23-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
@isTest
private class RMADeviceDetailControllerTest {
    
    @isTest
    static void testGetOrderDetailsValidationErrors() {
        Test.startTest();
        // Empty list
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(null, null, false);
        } catch (AuraHandledException e) {
        }

        // Duplicate entry
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{'SN-1', 'SN-1'}, null, false);
        } catch (AuraHandledException e) {
        }

        // Empty trimmed serial list
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{' ', ''}, null, false);
        } catch (AuraHandledException e) {
        }

        // Not found
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{'NON-EXISTENT'}, null, false);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @isTest
    static void testGetOrderDetailsSuccess() {
        // Setup data
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord = new Order__c(
            ERP_Order_ID__c = 'SO-999',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED',
            Desired_Ship_Date__c = System.today()
        );
        insert ord;

        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id,
            Order__c = ord.Id
        );
        insert ast;

        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-123',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Warranty_Start_Date__c = System.today().addDays(-10),
            Warranty_End_Date__c = System.today().addDays(10),
            Recalled__c = false
        );
        insert ali;

        Case c = new Case(Subject = 'Test Case', Status = 'New');
        insert c;

        Test.startTest();
        RMADeviceDetailController.OrderDetails details = RMADeviceDetailController.getOrderDetailsBySerialNumbers(
            new List<String>{'SN-123'}, c.Id, false
        );
        Test.stopTest();
    }

    @isTest
    static void testGetOrderDetailsMixedWarranty() {
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord = new Order__c(
            ERP_Order_ID__c = 'SO-999',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        insert ord;

        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id,
            Order__c = ord.Id
        );
        insert ast;

        Asset_Line_Item__c ali1 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-WARRANTY',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Warranty_Start_Date__c = System.today().addDays(-10),
            Warranty_End_Date__c = System.today().addDays(10)
        );
        Asset_Line_Item__c ali2 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-OUTOFWARRANTY',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Warranty_Start_Date__c = System.today().addDays(-100),
            Warranty_End_Date__c = System.today().addDays(-50)
        );
        insert new List<Asset_Line_Item__c>{ ali1, ali2 };

        Test.startTest();
        RMADeviceDetailController.OrderDetails details = RMADeviceDetailController.getOrderDetailsBySerialNumbers(
            new List<String>{'SN-WARRANTY', 'SN-OUTOFWARRANTY'}, null, false
        );
        Test.stopTest();
    }

    @isTest
    static void testGetOrderDetailsMultipleOrders() {
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord1 = new Order__c(
            ERP_Order_ID__c = 'SO-999',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        Order__c ord2 = new Order__c(
            ERP_Order_ID__c = 'SO-888',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        insert new List<Order__c>{ ord1, ord2 };

        Asset ast1 = new Asset(Name = 'Recall Asset 1', AccountId = acc.Id, Order__c = ord1.Id);
        Asset ast2 = new Asset(Name = 'Recall Asset 2', AccountId = acc.Id, Order__c = ord2.Id);
        insert new List<Asset>{ ast1, ast2 };

        Asset_Line_Item__c ali1 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-1',
            Order__c = ord1.Id,
            Asset__c = ast1.Id
        );
        Asset_Line_Item__c ali2 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-2',
            Order__c = ord2.Id,
            Asset__c = ast2.Id
        );
        insert new List<Asset_Line_Item__c>{ ali1, ali2 };

        Test.startTest();
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(
                new List<String>{'SN-1', 'SN-2'}, null, false
            );
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @isTest
    static void testGetCaseContactIdAndDetails() {
        Contact con = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            Email = 'john.doe@test.com',
            MobilePhone = '1234567890',
            Salutation = 'Mr.',
            Title = 'Manager',
            Phone = '111-222-3333',
            Fax = '444-555-6666'
        );
        insert con;

        Case c = new Case(Subject = 'Test', Status = 'New', ContactId = con.Id);
        insert c;

        Test.startTest();
        Id fetchedContactId = RMADeviceDetailController.getCaseContactId(c.Id);
        RMADeviceDetailController.ContactInfo details = RMADeviceDetailController.getContactDetails(con.Id);
        RMADeviceDetailController.ContactInfo detailsNull = RMADeviceDetailController.getContactDetails(null);
        Id fetchedContactIdNull = RMADeviceDetailController.getCaseContactId(null);
        Test.stopTest();
    }

    @isTest
    static void testCreateRMARecordAndSearchCases() {
        Case c = new Case(Subject = 'RMA Work', Status = 'New');
        insert c;

        String fieldsJson = '{"Case__c": "' + c.Id + '", "Device_Serial_Number__c": "SN-100", "Reason__c": "Defective", "Type__c": "Credit"}';

        Test.startTest();
        Id rmaId = RMADeviceDetailController.createRMARecord(fieldsJson);
        List<RMADeviceDetailController.CaseLookupWrapper> searchResult = RMADeviceDetailController.searchCases('');
        Test.stopTest();
    }

    @isTest
    static void testDuplicateActiveAssetLineItems() {
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord = new Order__c(
            ERP_Order_ID__c = 'SO-999',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        insert ord;

        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id,
            Order__c = ord.Id
        );
        insert ast;

        // Insert two active asset line items with the same serial number SN-DUP
        Asset_Line_Item__c ali1 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-DUP',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Recalled__c = false
        );
        Asset_Line_Item__c ali2 = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-DUP',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Recalled__c = false
        );
        insert new List<Asset_Line_Item__c>{ ali1, ali2 };

        Test.startTest();
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{'SN-DUP'}, null, false);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @isTest
    static void testNoActiveAssetLineItemsRecalled() {
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Order__c ord = new Order__c(
            ERP_Order_ID__c = 'SO-999',
            Billing_Account__c = acc.Id,
            Account_CID__c = 'CID-RECALL',
            Site_ID__c = 'ACCAN',
            Monetory_Currency_ID__c = 'USD',
            CurrencyIsoCode = 'USD',
            Entered_By__c = 'ERP',
            Order_End_Date__c = System.today(),
            ERP_Sales_Rep__c = 'TEST',
            Status__c = 'FIRMED'
        );
        insert ord;

        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id,
            Order__c = ord.Id
        );
        insert ast;

        // Insert a recalled asset line item
        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-RECALLED',
            Order__c = ord.Id,
            Asset__c = ast.Id,
            Recalled__c = true,
            Reason__c = 'Return to Credit'
        );
        insert ali;

        Test.startTest();
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{'SN-RECALLED'}, null, false);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @isTest
    static void testAssetLineItemNoLinkedOrder() {
        Account acc = new Account(Name = 'Recall Account');
        insert acc;

        Asset ast = new Asset(
            Name = 'Recall Asset',
            AccountId = acc.Id
        );
        insert ast;

        // Insert asset line item with Order__c = null
        Asset_Line_Item__c ali = new Asset_Line_Item__c(
            SerialNumber__c = 'SN-NOORDER',
            Asset__c = ast.Id,
            Order__c = null
        );
        insert ali;

        Test.startTest();
        try {
            RMADeviceDetailController.getOrderDetailsBySerialNumbers(new List<String>{'SN-NOORDER'}, null, false);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @isTest
    static void testCreateRMARecordInvalidField() {
        Case c = new Case(Subject = 'RMA Work Invalid', Status = 'New');
        insert c;

        // JSON has invalid/non-existent field to trigger field map catch exception block
        String fieldsJson = '{"Case__c": "' + c.Id + '", "Device_Serial_Number__c": "SN-100", "Invalid_Field_Name__c": "Value"}';

        Test.startTest();
        Id rmaId = RMADeviceDetailController.createRMARecord(fieldsJson);
        Test.stopTest();
    }
}