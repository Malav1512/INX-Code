public without sharing class PartnerPortalDeviceController {

    private static Id getLoggedInUserAccountId() {
        try {
            User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            if (u.ContactId != null) {
                List<Contact> contacts = [SELECT AccountId FROM Contact WHERE Id = :u.ContactId LIMIT 1];
                if (!contacts.isEmpty()) {
                    return contacts[0].AccountId;
                }
            }
            return null;
        } catch (Exception e) {
            return null;
        }
    }

    public class AssetWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String serial {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public String warrantyDate {get;set;}
        @AuraEnabled public String shipDate {get;set;}
        @AuraEnabled public String assignedTo {get;set;}
        
        public AssetWrapper() {}
        public AssetWrapper(Asset ast) {
            this.id = ast.Id;
            this.serial = ast.SerialNumber != null ? ast.SerialNumber : ast.Name;
            this.type = ast.Name;
            this.warrantyDate = ast.InstallDate != null ? ast.InstallDate.format() : '2026-12-31';
            this.shipDate = ast.PurchaseDate != null ? ast.PurchaseDate.format() : '2024-12-31';
            this.assignedTo = ast.Account.Name != null ? ast.Account.Name : 'Unassigned';
        }
        public AssetWrapper(Asset_Line_Item__c ali) {
            this.id = ali.Id;
            this.serial = ali.SerialNumber__c != null ? ali.SerialNumber__c : ali.Name;
            this.type = ali.Part_ID__c != null ? ali.Part_ID__c : ali.Name;
            this.warrantyDate = ali.Warranty_End_Date__c != null ? ali.Warranty_End_Date__c.format() : '';
            this.shipDate = ali.Warranty_Start_Date__c != null ? ali.Warranty_Start_Date__c.format() : '';
            this.assignedTo = ali.End_User_Account__r.Name != null ? ali.End_User_Account__r.Name : (ali.Asset__r.Account.Name != null ? ali.Asset__r.Account.Name : 'Unassigned');
        }
    }

    public class StatWrapper {
        @AuraEnabled public String label {get;set;}
        @AuraEnabled public String value {get;set;}
        @AuraEnabled public String icon {get;set;}
        @AuraEnabled public String iconClass {get;set;}
        
        public StatWrapper(String label, String value, String icon, String iconClass) {
            this.label = label;
            this.value = value;
            this.icon = icon;
            this.iconClass = iconClass;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<StatWrapper> getDeviceStats() {
        List<StatWrapper> stats = new List<StatWrapper>();
        try {
            Id accountId = getLoggedInUserAccountId();
            
            Integer totalDevices = 0;
            Integer activeDevices = 0;
            Integer unassignedDevices = 0;
            
            if (accountId != null) {
                activeDevices = [SELECT Count() FROM Asset_Line_Item__c WHERE Asset__r.AccountId = :accountId AND Warranty_End_Date__c >= :Date.today()];
                unassignedDevices = [SELECT Count() FROM Asset_Line_Item__c WHERE Asset__r.AccountId = :accountId AND End_User_Account__c = null];
            } else {
                activeDevices = [SELECT Count() FROM Asset_Line_Item__c WHERE Warranty_End_Date__c >= :Date.today()];
                unassignedDevices = [SELECT Count() FROM Asset_Line_Item__c WHERE End_User_Account__c = null];
            }
            totalDevices = activeDevices + unassignedDevices;
            
            stats.add(new StatWrapper('Total Devices', String.valueOf(totalDevices), 'standard:devices', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active', String.valueOf(activeDevices), 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Unassigned', String.valueOf(unassignedDevices), 'standard:record', 'icon-box icon-box-yellow'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            stats.add(new StatWrapper('Total Devices', '0', 'standard:devices', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active', '0', 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Unassigned', '0', 'standard:record', 'icon-box icon-box-yellow'));
        }
        return stats;
    }

    @AuraEnabled
    public static List<AssetWrapper> getAllDevices(String statusFilter) {
        List<AssetWrapper> results = new List<AssetWrapper>();
        try {
            Id accountId = getLoggedInUserAccountId();
            List<Asset_Line_Item__c> items;
            if (accountId != null) {
                String query =  'SELECT Id, Name, SerialNumber__c, Asset__c, Asset__r.Name, Asset__r.Account.Name, Part_ID__c, Warranty_End_Date__c, Warranty_Start_Date__c, End_User_Account__c, End_User_Account__r.Name FROM Asset_Line_Item__c WHERE Asset__r.AccountId = :accountId ';
                if (statusFilter == 'Active') {
                    query += ' AND Warranty_End_Date__c >= TODAY ';
                } else if (statusFilter == 'Unassigned') {
                    query += 'AND End_User_Account__c = null ';
                }
                query += 'ORDER BY Name ASC LIMIT 50';
                items = Database.query(query);
            } else {
                String query =  'SELECT Id, Name, SerialNumber__c, Asset__c, Asset__r.Name, Asset__r.Account.Name, Part_ID__c, Warranty_End_Date__c, Warranty_Start_Date__c, End_User_Account__c, End_User_Account__r.Name FROM Asset_Line_Item__c  ';
                if (statusFilter == 'Active') {
                    query += ' Where Warranty_End_Date__c >= TODAY ';
                } else if (statusFilter == 'Unassigned') {
                    query += 'WHERE End_User_Account__c = null ';
                }
                query += 'ORDER BY Name ASC LIMIT 50';
                items = Database.query(query);
            }
            for (Asset_Line_Item__c ali : items) {
                results.add(new AssetWrapper(ali));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        
        return results;
    }

    @AuraEnabled(cacheable=true)
    public static List<AssetWrapper> getUnassignedDevices() {
        List<AssetWrapper> results = new List<AssetWrapper>();
        try {
            Id partnerAccountId = getLoggedInUserAccountId();
            List<Asset_Line_Item__c> items;
            if (partnerAccountId != null) {
                items = [
                    SELECT Id, Name, SerialNumber__c, Part_ID__c
                    FROM Asset_Line_Item__c
                    WHERE Asset__r.AccountId = :partnerAccountId AND End_User_Account__c = null
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            } else {
                items = [
                    SELECT Id, Name, SerialNumber__c, Part_ID__c
                    FROM Asset_Line_Item__c
                    WHERE End_User_Account__c = null
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            }
            for (Asset_Line_Item__c ali : items) {
                AssetWrapper w = new AssetWrapper();
                w.id = ali.Id;
                w.serial = ali.SerialNumber__c != null ? ali.SerialNumber__c : ali.Name;
                w.type = ali.Part_ID__c != null ? ali.Part_ID__c : ali.Name;
                results.add(w);
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        
        return results;
    }

    @AuraEnabled
    public static Id saveCustomerWithServersAndDevices(
        String customerName, 
        String location, 
        String address, 
        List<Map<String, String>> servers, 
        List<String> deviceIds,
        List<Map<String, String>> contacts
    ) {
        try {
            // 1. Insert Account
            Id loggedInAccountId = getLoggedInUserAccountId();
            if (loggedInAccountId == null) {
                List<Account> partnerAccs = [SELECT Id FROM Account WHERE Name LIKE '%Partner%' LIMIT 1];
                if (!partnerAccs.isEmpty()) {
                    loggedInAccountId = partnerAccs[0].Id;
                } else {
                    List<Account> parentAccs = [SELECT ParentId FROM Account WHERE ParentId != null LIMIT 1];
                    if (!parentAccs.isEmpty()) {
                        loggedInAccountId = parentAccs[0].ParentId;
                    }
                }
            }
            Boolean autoApprove = LMSEndUserHandler.hasAutoApproval(loggedInAccountId);
            Account acc = new Account(
                Name = customerName,
                BillingCity = location,
                BillingStreet = address,
                ParentId = loggedInAccountId,
                LMS_Status__c = 'Pending Review'
            );
            Database.DMLOptions dml = new Database.DMLOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            dml.DuplicateRuleHeader.runAsCurrentUser = true;
            Database.SaveResult sr = Database.insert(acc, dml);
            if (!sr.isSuccess()) {
                String errorMsg = '';
                for (Database.Error err : sr.getErrors()) {
                    errorMsg += err.getMessage() + '; ';
                }
                throw new AuraHandledException('Error saving customer: ' + errorMsg);
            }
            
            // 1.2 Insert Partner Enduser Relationship
            if (loggedInAccountId != null) {
                Partner_Enduser_Relationship__c per = new Partner_Enduser_Relationship__c(
                    End_User_Account__c = acc.Id,
                    Partner_Account__c = loggedInAccountId,
                    LMS_Status__c = 'Pending Review'
                );
                insert per;
            }

            // Send notification email to Technical_Service_Team public group
            List<Id> adminGroupUsers = LMSEmailService.getPublicGroupUsers('Technical_Service_Team');
            if (!adminGroupUsers.isEmpty()) {
                LMSEmailService.sendEmailUsingTemplate(
                    'LMS_End_User_Approve_Reject_Template',
                    adminGroupUsers,
                    acc.Id
                );
            }
            
            // 1.5 Insert Contacts
            if (contacts != null && !contacts.isEmpty()) {
                List<Contact> contactsToInsert = new List<Contact>();
                for (Map<String, String> con : contacts) {
                    String fullName = con.get('name');
                    String firstName = '';
                    String lastName = fullName;
                    if (String.isNotBlank(fullName) && fullName.contains(' ')) {
                        firstName = fullName.substringBefore(' ');
                        lastName = fullName.substringAfter(' ');
                    }
                    contactsToInsert.add(new Contact(
                        FirstName = firstName,
                        LastName = String.isNotBlank(lastName) ? lastName : 'Unknown',
                        Email = con.get('email'),
                        Title = con.get('role'),
                        Phone = con.get('phone'),
                        AccountId = acc.Id
                    ));
                }
                Database.DMLOptions dmlContact = new Database.DMLOptions();
                dmlContact.DuplicateRuleHeader.allowSave = true;
                dmlContact.DuplicateRuleHeader.runAsCurrentUser = true;
                List<Database.SaveResult> srs = Database.insert(contactsToInsert, dmlContact);
                for (Database.SaveResult csr : srs) {
                    if (!csr.isSuccess()) {
                        String errorMsg = '';
                        for (Database.Error err : csr.getErrors()) {
                            errorMsg += err.getMessage() + '; ';
                        }
                        throw new AuraHandledException('Error saving customer contact: ' + errorMsg);
                    }
                }
            }
            
            // 2. Insert Servers
            if (servers != null && !servers.isEmpty()) {
                List<Server__c> serversToInsert = new List<Server__c>();
                for (Map<String, String> srv : servers) {
                    String osVal = srv.get('operatingSystem');
                    String envVal = srv.get('serverEnvironment');
                    serversToInsert.add(new Server__c(
                        Name = srv.get('name'),
                        MachineKey__c = srv.get('machineCode'),
                        Description__c = srv.get('description'),
                        IsActive__c = srv.get('status') == 'Active',
                        Account__c = acc.Id,
                        OperatingSystem__c = osVal,
                        ServerEnvironment__c = envVal,
                        LMS_Status__c = autoApprove ? 'Approved' : 'Pending Review'
                    ));
                }
                insert serversToInsert;
            }
            
            // 3. Assign Devices (Asset Line Items)
            if (deviceIds != null && !deviceIds.isEmpty()) {
                List<Asset_Line_Item__c> assetsToUpdate = new List<Asset_Line_Item__c>();
                for (String devId : deviceIds) {
                    if (!devId.startsWith('MOCK_')) {
                        assetsToUpdate.add(new Asset_Line_Item__c(
                            Id = devId,
                            End_User_Account__c = acc.Id
                        ));
                    }
                }
                if (!assetsToUpdate.isEmpty()) {
                    update assetsToUpdate;
                }
            }
            return acc.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error saving customer: ' + e.getMessage());
        }
    }

    // ─── Edit Customer Support ──────────────────────────────────────

    public class EditCustomerWrapper {
        @AuraEnabled public String accountId {get;set;}
        @AuraEnabled public String customerName {get;set;}
        @AuraEnabled public String location {get;set;}
        @AuraEnabled public String address {get;set;}
        @AuraEnabled public List<Map<String, String>> contacts {get;set;}
        @AuraEnabled public List<Map<String, String>> servers {get;set;}
        @AuraEnabled public List<Map<String, String>> devices {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static EditCustomerWrapper getCustomerForEdit(String accountId) {
        EditCustomerWrapper wrapper = new EditCustomerWrapper();
        wrapper.contacts = new List<Map<String, String>>();
        wrapper.servers = new List<Map<String, String>>();
        wrapper.devices = new List<Map<String, String>>();

        try {
            if (String.isBlank(accountId)) {
                throw new AuraHandledException('Account Id is required');
            }

            Account acc = [
                SELECT Id, Name, BillingCity, BillingStreet
                FROM Account
                WHERE Id = :accountId
                LIMIT 1
            ];

            wrapper.accountId = acc.Id;
            wrapper.customerName = acc.Name;
            wrapper.location = acc.BillingCity != null ? acc.BillingCity : '';
            wrapper.address = acc.BillingStreet != null ? acc.BillingStreet : '';

            // Contacts
            for (Contact c : [SELECT Id, Name, Title, Email, Phone FROM Contact WHERE AccountId = :accountId ORDER BY Name ASC]) {
                Map<String, String> cm = new Map<String, String>();
                cm.put('id', c.Id);
                cm.put('name', c.Name);
                cm.put('role', c.Title != null ? c.Title : '');
                cm.put('email', c.Email != null ? c.Email : '');
                cm.put('phone', c.Phone != null ? c.Phone : '');
                wrapper.contacts.add(cm);
            }

            // Servers
            for (Server__c s : [SELECT Id, Name, MachineKey__c, Description__c, IsActive__c, OperatingSystem__c, ServerEnvironment__c FROM Server__c WHERE Account__c = :accountId ORDER BY Name ASC]) {
                Map<String, String> sm = new Map<String, String>();
                sm.put('id', s.Id);
                sm.put('name', s.Name);
                sm.put('machineCode', s.MachineKey__c != null ? s.MachineKey__c : '');
                sm.put('description', s.Description__c != null ? s.Description__c : '');
                sm.put('status', s.IsActive__c ? 'Active' : 'Inactive');
                sm.put('operatingSystem', s.OperatingSystem__c != null ? s.OperatingSystem__c : '');
                sm.put('serverEnvironment', s.ServerEnvironment__c != null ? s.ServerEnvironment__c : '');
                wrapper.servers.add(sm);
            }

            // Devices (Asset Line Items)
            for (Asset_Line_Item__c a : [SELECT Id, Name, SerialNumber__c, Part_ID__c FROM Asset_Line_Item__c WHERE End_User_Account__c = :accountId ORDER BY Name ASC]) {
                Map<String, String> dm = new Map<String, String>();
                dm.put('id', a.Id);
                dm.put('name', a.Name);
                dm.put('serial', a.SerialNumber__c != null ? a.SerialNumber__c : a.Name);
                dm.put('type', a.Part_ID__c != null ? a.Part_ID__c : a.Name);
                wrapper.devices.add(dm);
            }

        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Error loading customer for edit: ' + e.getMessage());
        }
        return wrapper;
    }

    @AuraEnabled
    public static Id updateCustomerWithServersAndDevices(
        String accountId,
        String customerName,
        String location,
        String address,
        List<Map<String, String>> contacts,
        List<Map<String, String>> servers,
        List<String> deviceIds,
        List<String> removedContactIds,
        List<String> removedServerIds,
        List<String> removedDeviceIds
    ) {
        try {
            // 1. Update Account
            Account acc = new Account(
                Id = accountId,
                Name = customerName,
                BillingCity = location,
                BillingStreet = address
            );
            Database.DMLOptions dml = new Database.DMLOptions();
            dml.DuplicateRuleHeader.allowSave = true;
            dml.DuplicateRuleHeader.runAsCurrentUser = true;
            Database.SaveResult sr = Database.update(acc, dml);
            if (!sr.isSuccess()) {
                String errorMsg = '';
                for (Database.Error err : sr.getErrors()) {
                    errorMsg += err.getMessage() + '; ';
                }
                throw new AuraHandledException('Error updating customer: ' + errorMsg);
            }

            // 2. Delete removed Contacts
            if (removedContactIds != null && !removedContactIds.isEmpty()) {
                List<Contact> toDelete = new List<Contact>();
                for (String cId : removedContactIds) {
                    if (String.isNotBlank(cId) && !cId.startsWith('contact_')) {
                        toDelete.add(new Contact(Id = cId));
                    }
                }
                if (!toDelete.isEmpty()) {
                    delete toDelete;
                }
            }

            // 3. Upsert Contacts (existing ones have real Ids, new ones don't)
            if (contacts != null && !contacts.isEmpty()) {
                List<Contact> contactsToInsert = new List<Contact>();
                List<Contact> contactsToUpdate = new List<Contact>();
                for (Map<String, String> con : contacts) {
                    String conId = con.get('id');
                    String fullName = con.get('name');
                    String firstName = '';
                    String lastName = fullName;
                    if (String.isNotBlank(fullName) && fullName.contains(' ')) {
                        firstName = fullName.substringBefore(' ');
                        lastName = fullName.substringAfter(' ');
                    }
                    if (String.isNotBlank(conId) && !conId.startsWith('contact_')) {
                        // Existing contact – update
                        contactsToUpdate.add(new Contact(
                            Id = conId,
                            FirstName = firstName,
                            LastName = String.isNotBlank(lastName) ? lastName : 'Unknown',
                            Email = con.get('email'),
                            Title = con.get('role'),
                            Phone = con.get('phone')
                        ));
                    } else {
                        // New contact – insert
                        contactsToInsert.add(new Contact(
                            FirstName = firstName,
                            LastName = String.isNotBlank(lastName) ? lastName : 'Unknown',
                            Email = con.get('email'),
                            Title = con.get('role'),
                            Phone = con.get('phone'),
                            AccountId = accountId
                        ));
                    }
                }
                if (!contactsToUpdate.isEmpty()) {
                    Database.DMLOptions dmlContact = new Database.DMLOptions();
                    dmlContact.DuplicateRuleHeader.allowSave = true;
                    dmlContact.DuplicateRuleHeader.runAsCurrentUser = true;
                    List<Database.SaveResult> srs = Database.update(contactsToUpdate, dmlContact);
                    for (Database.SaveResult csr : srs) {
                        if (!csr.isSuccess()) {
                            String errorMsg = '';
                            for (Database.Error err : csr.getErrors()) {
                                errorMsg += err.getMessage() + '; ';
                            }
                            throw new AuraHandledException('Error updating customer contact: ' + errorMsg);
                        }
                    }
                }
                if (!contactsToInsert.isEmpty()) {
                    Database.DMLOptions dmlContact = new Database.DMLOptions();
                    dmlContact.DuplicateRuleHeader.allowSave = true;
                    dmlContact.DuplicateRuleHeader.runAsCurrentUser = true;
                    List<Database.SaveResult> srs = Database.insert(contactsToInsert, dmlContact);
                    for (Database.SaveResult csr : srs) {
                        if (!csr.isSuccess()) {
                            String errorMsg = '';
                            for (Database.Error err : csr.getErrors()) {
                                errorMsg += err.getMessage() + '; ';
                            }
                            throw new AuraHandledException('Error saving customer contact: ' + errorMsg);
                        }
                    }
                }
            }

            // 4. Delete removed Servers
            if (removedServerIds != null && !removedServerIds.isEmpty()) {
                List<Server__c> toDelete = new List<Server__c>();
                for (String sId : removedServerIds) {
                    if (String.isNotBlank(sId) && !sId.startsWith('server_')) {
                        toDelete.add(new Server__c(Id = sId));
                    }
                }
                if (!toDelete.isEmpty()) {
                    delete toDelete;
                }
            }

            // 5. Upsert Servers
            if (servers != null && !servers.isEmpty()) {
                List<Server__c> serversToInsert = new List<Server__c>();
                List<Server__c> serversToUpdate = new List<Server__c>();
                for (Map<String, String> srv : servers) {
                    String srvId = srv.get('id');
                    String osVal = srv.get('operatingSystem');
                    String envVal = srv.get('serverEnvironment');
                    if (String.isNotBlank(srvId) && !srvId.startsWith('server_')) {
                        serversToUpdate.add(new Server__c(
                            Id = srvId,
                            Name = srv.get('name'),
                            MachineKey__c = srv.get('machineCode'),
                            Description__c = srv.get('description'),
                            IsActive__c = srv.get('status') == 'Active',
                            OperatingSystem__c = osVal,
                            ServerEnvironment__c = envVal
                        ));
                    } else {
                        serversToInsert.add(new Server__c(
                            Name = srv.get('name'),
                            MachineKey__c = srv.get('machineCode'),
                            Description__c = srv.get('description'),
                            IsActive__c = srv.get('status') == 'Active',
                            Account__c = accountId,
                            OperatingSystem__c = osVal,
                            ServerEnvironment__c = envVal,
                            LMS_Status__c = 'Pending Review'
                        ));
                    }
                }
                if (!serversToUpdate.isEmpty()) update serversToUpdate;
                if (!serversToInsert.isEmpty()) insert serversToInsert;
            }

            // 6. Unassign removed Devices
            if (removedDeviceIds != null && !removedDeviceIds.isEmpty()) {
                List<Asset_Line_Item__c> toUnassign = new List<Asset_Line_Item__c>();
                for (String devId : removedDeviceIds) {
                    if (String.isNotBlank(devId) && !devId.startsWith('MOCK_')) {
                        toUnassign.add(new Asset_Line_Item__c(Id = devId, End_User_Account__c = null));
                    }
                }
                if (!toUnassign.isEmpty()) update toUnassign;
            }

            // 7. Assign new Devices
            if (deviceIds != null && !deviceIds.isEmpty()) {
                List<Asset_Line_Item__c> assetsToUpdate = new List<Asset_Line_Item__c>();
                for (String devId : deviceIds) {
                    if (!devId.startsWith('MOCK_')) {
                        assetsToUpdate.add(new Asset_Line_Item__c(
                            Id = devId,
                            End_User_Account__c = accountId
                        ));
                    }
                }
                if (!assetsToUpdate.isEmpty()) update assetsToUpdate;
            }

            return accountId;
        } catch (Exception e) {
            throw new AuraHandledException('Error updating customer: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static Boolean validateServerMachineCode(String machineCode) {
        if (String.isBlank(machineCode)) {
            return false;
        }
        return LMSServerAPIService.validateMachineKey(machineCode);
    }
}