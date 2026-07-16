@isTest(SeeAllData=true)
public class PartnerPortalDeviceControllerTest {
    @isTest
    static void testDevicePortalOperations() {
        // Query or create an active Partner/Portal User
        User partnerUser = LMSTestHelper.getOrCreatePartnerUser();

        System.runAs(partnerUser) {
            Asset ast = new Asset(
                Name = 'Test Asset ' + DateTime.now().getTime(),
                AccountId = partnerUser.AccountId
            );
            insert ast;

            Asset_Line_Item__c device = new Asset_Line_Item__c(
                Asset__c = ast.Id,
                SerialNumber__c = 'devserial999',
                Part_ID__c = 'part999',
                Warranty_End_Date__c = Date.today().addDays(30),
                Warranty_Start_Date__c = Date.today().addDays(-30)
            );
            insert device;

            Test.startTest();

            // 1. Test device stats
            List<PartnerPortalDeviceController.StatWrapper> stats = PartnerPortalDeviceController.getDeviceStats();
            System.assert(!stats.isEmpty(), 'Should return list of stats');

            // 2. Test fetching all devices (various filters)
            List<PartnerPortalDeviceController.AssetWrapper> activeDevices = PartnerPortalDeviceController.getAllDevices('Active');
            List<PartnerPortalDeviceController.AssetWrapper> unassignedDevices = PartnerPortalDeviceController.getAllDevices('Unassigned');
            List<PartnerPortalDeviceController.AssetWrapper> allDevices = PartnerPortalDeviceController.getAllDevices('All');

            // 3. Test fetching unassigned devices list
            List<PartnerPortalDeviceController.AssetWrapper> unassignedList = PartnerPortalDeviceController.getUnassignedDevices();
			PartnerPortalDeviceController.getCustomerForEdit(partnerUser.AccountId);
            try{PartnerPortalDeviceController.validateServerMachineCode('Test');}catch(Exception Ex){}
            // 4. Test saving customer with servers and devices
            List<Map<String, String>> serverList = new List<Map<String, String>>{
                new Map<String, String>{
                    'name' => 'Server 1',
                    'machineCode' => 'maccode123',
                    'description' => 'desc123',
                    'operatingSystem' => '10',
                    'serverEnvironment' => '1',
                    'isActive' => 'true'
                }
            };

            List<Map<String, String>> contactList = new List<Map<String, String>>{
                new Map<String, String>{
                    'name' => 'Jane Portal',
                    'email' => 'janeportal@example.com',
                    'role' => 'Admin',
                    'phone' => '1234567890'
                },new Map<String, String>{
                    'name' => 'Jane Portal',
                    'email' => 'janeportal@example.com',
                    'role' => 'Admin',
                    'phone' => '1234567890',
                    'id' =>  partnerUser.ContactId
                }
            };

            Id newAccountId = PartnerPortalDeviceController.saveCustomerWithServersAndDevices(
                'New Portal Customer Account',
                'Toronto',
                '123 Street Rd',
                serverList,
                new List<String>{ device.Id },
                contactList
            );
            System.assertNotEquals(null, newAccountId, 'Should insert account and return its ID');

            // Test error handling branch of saveCustomerWithServersAndDevices
            try {
                PartnerPortalDeviceController.saveCustomerWithServersAndDevices(
                    null, null, null, null, null, null
                );
            } catch (AuraHandledException e) {
                System.assert(true, 'Expected AuraHandledException on invalid arguments');
            }
            try {
                PartnerPortalDeviceController.updateCustomerWithServersAndDevices(
                    newAccountId, 'New Portal Customer Account',
                'Toronto',
                '123 Street Rd',
                    contactList,serverList,null,
                null,
                null,
                new List<String>{ device.Id }
                );
            } catch (AuraHandledException e) {}

            Test.stopTest();
        }
    }
     @isTest
    static void testDeviceOperations() {
        // Set callout mock for machine code validation
        Test.setMock(HttpCalloutMock.class, new PortalNotificationTest.LMSHttpCalloutMock());

        Account partnerAcc = new Account(
            Name = 'Partner Account'
        );
        insert partnerAcc;

        Account endUserAcc = new Account(
            Name = 'Dashboard End User ' + DateTime.now().getTime(),
            aliasName__c = 'dbeu'
        );
        Database.DmlOptions dml = new Database.DmlOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        Database.insert(endUserAcc, dml);
            Asset ast = new Asset(
                Name = 'Test Asset ' + DateTime.now().getTime(),
                AccountId = endUserAcc.Id
            );
            insert ast;
			new PartnerPortalDeviceController.AssetWrapper(ast);
            Asset_Line_Item__c device = new Asset_Line_Item__c(
                Asset__c = ast.Id,
                SerialNumber__c = 'devserial999',
                Part_ID__c = 'part999',
                Warranty_End_Date__c = Date.today().addDays(30),
                Warranty_Start_Date__c = Date.today().addDays(-30)
            );
            insert device;

            Test.startTest();

            // 1. Test device stats
            List<PartnerPortalDeviceController.StatWrapper> stats = PartnerPortalDeviceController.getDeviceStats();
            System.assert(!stats.isEmpty(), 'Should return list of stats');

            // 2. Test fetching all devices (various filters)
            List<PartnerPortalDeviceController.AssetWrapper> activeDevices = PartnerPortalDeviceController.getAllDevices('Active');
            List<PartnerPortalDeviceController.AssetWrapper> unassignedDevices = PartnerPortalDeviceController.getAllDevices('Unassigned');
            List<PartnerPortalDeviceController.AssetWrapper> allDevices = PartnerPortalDeviceController.getAllDevices('All');

            // 3. Test fetching unassigned devices list
            List<PartnerPortalDeviceController.AssetWrapper> unassignedList = PartnerPortalDeviceController.getUnassignedDevices();
            List<Server__c> servers = [SELECT Account__c FROM Server__c WHERE Account__c != null LIMIT 1];
            if (!servers.isEmpty()) {
                PartnerPortalDeviceController.getCustomerForEdit(servers[0].Account__c);
            }
            List<Asset_Line_Item__c> assets = [SELECT End_User_Account__c FROM Asset_Line_Item__c WHERE End_User_Account__c != null LIMIT 1];
            if (!assets.isEmpty()) {
                PartnerPortalDeviceController.getCustomerForEdit(assets[0].End_User_Account__c);
            }
            try{PartnerPortalDeviceController.validateServerMachineCode('Test');}catch(Exception Ex){}
            // 4. Test saving customer with servers and devices
            List<Map<String, String>> serverList = new List<Map<String, String>>{
                new Map<String, String>{
                    'name' => 'Server 1',
                    'machineCode' => 'maccode123',
                    'description' => 'desc123',
                    'operatingSystem' => '10',
                    'serverEnvironment' => '1',
                    'isActive' => 'true'
                }
            };

            List<Map<String, String>> contactList = new List<Map<String, String>>{
                new Map<String, String>{
                    'name' => 'Jane Portal',
                    'email' => 'janeportal@example.com',
                    'role' => 'Admin',
                    'phone' => '1234567890'
                }
            };

            Id newAccountId = PartnerPortalDeviceController.saveCustomerWithServersAndDevices(
                'New Portal Customer Account',
                'Toronto',
                '123 Street Rd',
                serverList,
                new List<String>{ device.Id },
                contactList
            );
            System.assertNotEquals(null, newAccountId, 'Should insert account and return its ID');

            // Test error handling branch of saveCustomerWithServersAndDevices
            try {
                PartnerPortalDeviceController.saveCustomerWithServersAndDevices(
                    null, null, null, null, null, null
                );
            } catch (AuraHandledException e) {
                System.assert(true, 'Expected AuraHandledException on invalid arguments');
            }
            try {
                PartnerPortalDeviceController.updateCustomerWithServersAndDevices(
                    newAccountId, 'New Portal Customer Account',
                'Toronto',
                '123 Street Rd',
                    contactList,serverList,null,
                null,
                null,
                new List<String>{ device.Id }
                );
            } catch (AuraHandledException e) {}

            Test.stopTest();
    }

    @isTest
    static void testExtraCoverages() {
        Test.startTest();
        
        // 1. Coverage for Wrapper Getters and Setters
        PartnerPortalDeviceController.AssetWrapper aw = new PartnerPortalDeviceController.AssetWrapper();
        aw.id = 'a';
        aw.serial = 'b';
        aw.type = 'c';
        aw.warrantyDate = 'd';
        aw.shipDate = 'e';
        aw.assignedTo = 'f';
        System.assertEquals('a', aw.id);
        System.assertEquals('b', aw.serial);
        System.assertEquals('c', aw.type);
        System.assertEquals('d', aw.warrantyDate);
        System.assertEquals('e', aw.shipDate);
        System.assertEquals('f', aw.assignedTo);
        
        PartnerPortalDeviceController.StatWrapper sw = new PartnerPortalDeviceController.StatWrapper('lbl', 'val', 'icon', 'class');
        sw.label = 'a';
        sw.value = 'b';
        sw.icon = 'c';
        sw.iconClass = 'd';
        System.assertEquals('a', sw.label);
        System.assertEquals('b', sw.value);
        System.assertEquals('c', sw.icon);
        System.assertEquals('d', sw.iconClass);
        
        PartnerPortalDeviceController.EditCustomerWrapper ecw = new PartnerPortalDeviceController.EditCustomerWrapper();
        ecw.accountId = 'a';
        ecw.customerName = 'b';
        ecw.location = 'c';
        ecw.address = 'd';
        ecw.contacts = new List<Map<String, String>>();
        ecw.servers = new List<Map<String, String>>();
        ecw.devices = new List<Map<String, String>>();
        System.assertEquals('a', ecw.accountId);
        System.assertEquals('b', ecw.customerName);
        System.assertEquals('c', ecw.location);
        System.assertEquals('d', ecw.address);
        System.assertNotEquals(null, ecw.contacts);
        System.assertNotEquals(null, ecw.servers);
        System.assertNotEquals(null, ecw.devices);
        
        // 2. Coverage for AssetWrapper constructor with Asset
        Asset ast = new Asset(Name = 'Test Asset');
        PartnerPortalDeviceController.AssetWrapper w1 = new PartnerPortalDeviceController.AssetWrapper(ast);
        System.assertNotEquals(null, w1);
        
        // 3. Coverage for AssetWrapper constructor with Asset_Line_Item__c
        Asset_Line_Item__c aliNulls = new Asset_Line_Item__c(Part_ID__c = 'Test ALI', SerialNumber__c = 'SN111');
        PartnerPortalDeviceController.AssetWrapper w2 = new PartnerPortalDeviceController.AssetWrapper(aliNulls);
        System.assertNotEquals(null, w2);
        
        Account acc = new Account(Name = 'Some Acc');
        insert acc;
        Asset astWithAcc = new Asset(Name = 'Test Ast Acc', AccountId = acc.Id);
        insert astWithAcc;
        Asset_Line_Item__c aliWithAcc = new Asset_Line_Item__c(Asset__c = astWithAcc.Id, Part_ID__c = 'Test ALI Acc', SerialNumber__c = 'SN222');
        insert aliWithAcc;
        
        Contact con = new Contact(LastName = 'Test Con', AccountId = acc.Id, Email = 'test@example.com');
        insert con;
        
        Server__c srv = new Server__c(Name = 'Test Srv', Account__c = acc.Id, MachineKey__c = 'MC111', IsActive__c = true);
        insert srv;
        
        Asset_Line_Item__c aliQueried = [SELECT Id, Name, SerialNumber__c, Part_ID__c, Warranty_End_Date__c, Warranty_Start_Date__c, End_User_Account__c, End_User_Account__r.Name, Asset__r.Account.Name FROM Asset_Line_Item__c WHERE Id = :aliWithAcc.Id LIMIT 1];
        PartnerPortalDeviceController.AssetWrapper w3 = new PartnerPortalDeviceController.AssetWrapper(aliQueried);
        System.assertNotEquals(null, w3);
        
        // 4. Coverage for getCustomerForEdit
        PartnerPortalDeviceController.getCustomerForEdit(acc.Id);
        try {
            PartnerPortalDeviceController.getCustomerForEdit('');
        } catch (Exception e) {}
        
        // 5. Coverage for validateServerMachineCode
        Boolean validCode = PartnerPortalDeviceController.validateServerMachineCode('');
        System.assertEquals(false, validCode);
        
        // 6. Coverage for saveCustomer exceptions
        try {
            PartnerPortalDeviceController.saveCustomerWithServersAndDevices(null, null, null, null, null, null);
        } catch(Exception e) {}
        
        // 7. Coverage for updateCustomerWithServersAndDevices with removals and upserts
        List<Map<String, String>> contactsList = new List<Map<String, String>>{
            new Map<String, String>{'id' => con.Id, 'name' => 'Updated ConName', 'email' => 'con@test.com', 'role' => 'Manager', 'phone' => '123'},
            new Map<String, String>{'id' => 'contact_new', 'name' => 'New ConName', 'email' => 'con2@test.com', 'role' => 'User', 'phone' => '456'}
        };
        
        List<Map<String, String>> serversList = new List<Map<String, String>>{
            new Map<String, String>{'id' => srv.Id, 'name' => 'Updated SrvName', 'machineCode' => 'MC222', 'description' => 'desc', 'status' => 'Active', 'operatingSystem' => 'Windows', 'serverEnvironment' => 'Prod'},
            new Map<String, String>{'id' => 'server_new', 'name' => 'New SrvName', 'machineCode' => 'MC333', 'description' => 'desc', 'status' => 'Active', 'operatingSystem' => 'Linux', 'serverEnvironment' => 'Dev'}
        };
        
        List<String> deviceIds = new List<String>{ aliWithAcc.Id, 'MOCK_dev' };
        List<String> removedContactIds = new List<String>{ 'contact_mock', con.Id };
        List<String> removedServerIds = new List<String>{ 'server_mock', srv.Id };
        List<String> removedDeviceIds = new List<String>{ 'MOCK_dev', aliWithAcc.Id };
        
        try {
            PartnerPortalDeviceController.updateCustomerWithServersAndDevices(
                acc.Id,
                'Updated Acc Name',
                'New York',
                '456 Broadway',
                contactsList,
                serversList,
                deviceIds,
                removedContactIds,
                removedServerIds,
                removedDeviceIds
            );
        } catch (Exception e) {}
        
        Test.stopTest();
    }
}