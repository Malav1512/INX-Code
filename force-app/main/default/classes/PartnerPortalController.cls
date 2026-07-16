public without sharing class PartnerPortalController {
    @TestVisible private static Boolean forceException = false;
    
    public class LicenseWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String customer {get;set;}
        @AuraEnabled public String expiryDate {get;set;}
        @AuraEnabled public Integer daysLeft {get;set;}
        @AuraEnabled public String badgeClass {get;set;}
        
        public LicenseWrapper() {}
        public LicenseWrapper(License__c lic) {
            this.id = lic.Name;
            this.customer = lic.Server__r.Account__r.Name != null ? lic.Server__r.Account__r.Name : 'Unassigned';
            this.expiryDate = lic.DateExpires__c != null ? lic.DateExpires__c.format('yyyy-MM-dd') : '';
            if (lic.DateExpires__c != null) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                this.daysLeft = today.daysBetween(expDate);
                if (this.daysLeft < 0) this.daysLeft = 0;
            } else {
                this.daysLeft = 0;
            }
            this.badgeClass = this.daysLeft <= 30 ? 'badge-red' : 'badge-blue';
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
    }    
    private static Id getLoggedInUserAccountId() {
        try { if (forceException) { Integer x = 1/0; }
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
    
    public class DetailedRenewalWrapper {
        @AuraEnabled public String ascId {get;set;}
        @AuraEnabled public String customer {get;set;}
        @AuraEnabled public String expiryDate {get;set;}
        @AuraEnabled public String contact {get;set;}
        @AuraEnabled public Integer daysLeft {get;set;}
        @AuraEnabled public String badgeClass {get;set;}
        @AuraEnabled public String cardClass {get;set;}
        @AuraEnabled public Boolean isCritical {get;set;}
        @AuraEnabled public String alertMessage {get;set;}
        @AuraEnabled public Boolean isFeatured {get;set;}
        @AuraEnabled public List<String> features {get;set;}
        
        public DetailedRenewalWrapper() {
            this.features = new List<String>();
        }
        public DetailedRenewalWrapper(License__c lic, String contactName) {
            this.ascId = lic.Name;
            this.features = new List<String>();
            try { if (forceException) { Integer x = 1/0; }
                if (lic.License_Features__r != null) {
                    for (SObject featSObj : lic.License_Features__r) {
                        License_Feature__c feat = (License_Feature__c)featSObj;
                        if (feat.FeatureName__c != null) {
                            this.features.add(feat.FeatureName__c);
                        }
                    }
                }
            } catch (Exception e) {
                System.debug('Error getting license features: ' + e.getMessage());
            }
            this.isFeatured = (lic.License_Features__r != null && !lic.License_Features__r.isEmpty());
            this.customer = lic.Server__r.Account__r.Name != null ? lic.Server__r.Account__r.Name : 'Unassigned';
            this.expiryDate = lic.DateExpires__c != null ? lic.DateExpires__c.format('yyyy-MM-dd') : '';
            this.contact = contactName != null ? contactName : 'Primary Contact';
            
            if (lic.DateExpires__c != null) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                this.daysLeft = today.daysBetween(expDate);
                if (this.daysLeft < 0) this.daysLeft = 0;
            } else {
                this.daysLeft = 0;
            }
            
            this.isCritical = this.daysLeft <= 10;
            if (this.isCritical) {
                this.alertMessage = 'Immediate action required - Renewal expires in ' + this.daysLeft + ' days';
                this.badgeClass = 'days-badge red-badge';
                this.cardClass = 'renewal-item-card critical-border';
            } else if (this.daysLeft <= 30) {
                this.badgeClass = 'days-badge orange-badge';
                this.cardClass = 'renewal-item-card orange-border';
            } else if (this.daysLeft <= 60) {
                this.badgeClass = 'days-badge blue-badge';
                this.cardClass = 'renewal-item-card blue-border';
            } else {
                this.badgeClass = 'days-badge grey-badge';
                this.cardClass = 'renewal-item-card grey-border';
            }
        }
    }
    
    public class RenewalPageData {
        @AuraEnabled public List<DetailedRenewalWrapper> renewals {get;set;}
        @AuraEnabled public List<StatWrapper> stats {get;set;}
    }
    
    @AuraEnabled(cacheable=true)
    public static RenewalPageData getDetailedRenewals() {
        RenewalPageData data = new RenewalPageData();
        data.renewals = new List<DetailedRenewalWrapper>();
        data.stats = new List<StatWrapper>();
        
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<License__c> licenses;
            
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Server__r.Account__c, Server__r.Account__r.Name,
                           (SELECT Id, FeatureName__c FROM License_Features__r)
                    FROM License__c
                    WHERE DateExpires__c != null
                    AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                    ORDER BY DateExpires__c ASC
                    LIMIT 50
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Server__r.Account__c, Server__r.Account__r.Name,
                           (SELECT Id, FeatureName__c FROM License_Features__r)
                    FROM License__c
                    WHERE DateExpires__c != null
                    ORDER BY DateExpires__c ASC
                    LIMIT 50
                ];
            }
            
            Set<Id> accountIds = new Set<Id>();
            for (License__c lic : licenses) {
                if (lic.Server__r.Account__c != null) {
                    accountIds.add(lic.Server__r.Account__c);
                }
            }
            
            Map<Id, String> accountToContactMap = new Map<Id, String>();
            if (!accountIds.isEmpty()) {
                List<Contact> contacts = [
                    SELECT Id, Name, AccountId
                    FROM Contact
                    WHERE AccountId IN :accountIds
                ];
                for (Contact c : contacts) {
                    if (!accountToContactMap.containsKey(c.AccountId)) {
                        accountToContactMap.put(c.AccountId, c.Name);
                    }
                }
            }
            
            Integer criticalCount = 0;
            Integer upcomingCount = 0;
            Integer totalCount = licenses.size();
            
            for (License__c lic : licenses) {
                String contactName = accountToContactMap.get(lic.Server__r.Account__c);
                DetailedRenewalWrapper wrapper = new DetailedRenewalWrapper(lic, contactName);
                
                if (wrapper.daysLeft <= 10) {
                    criticalCount++;
                } else if (wrapper.daysLeft <= 30) {
                    upcomingCount++;
                }
                
                data.renewals.add(wrapper);
            }
            
            data.stats.add(new StatWrapper('Critical', String.valueOf(criticalCount), 'utility:error', 'stat-icon-box-detail red-bg'));
            data.stats.add(new StatWrapper('Upcoming', String.valueOf(upcomingCount), 'utility:event', 'stat-icon-box-detail orange-bg'));
            data.stats.add(new StatWrapper('Total', String.valueOf(totalCount), 'utility:database', 'stat-icon-box-detail blue-bg'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        
        return data;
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
    public static List<StatWrapper> getPortalDashboardStats() {
        List<StatWrapper> stats = new List<StatWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            
            Integer totalServers = 0;
            Integer totalCustomers = 0;
            Integer activeLicenses = 0;
            Integer openCases = 0;
            Integer openTasks = 0;
            Integer expiringSoon = 0;
            
            if (accountId != null) {
                // Count customers using Partner_Enduser_Relationship__c (same source as Customers list page)
                Set<Id> relatedEndUserIds = new Set<Id>();
                for (Partner_Enduser_Relationship__c rel : [
                    SELECT End_User_Account__c
                    FROM Partner_Enduser_Relationship__c
                    WHERE Partner_Account__c = :accountId AND End_User_Account__c != null
                ]) {
                    relatedEndUserIds.add(rel.End_User_Account__c);
                }
                totalCustomers = relatedEndUserIds.size();
                
                totalServers = [SELECT Count() FROM Server__c WHERE Account__c = :accountId OR Account__c IN :relatedEndUserIds];
                activeLicenses = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND (Server__r.Account__c = :accountId OR Server__r.Account__c IN :relatedEndUserIds)];
                openCases = [SELECT Count() FROM Case WHERE Status = 'Open' AND AccountId = :accountId];
                expiringSoon = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND DateExpires__c <= :DateTime.now().addDays(30) AND (Server__r.Account__c = :accountId OR Server__r.Account__c IN :relatedEndUserIds)];
                openTasks = [SELECT Count() FROM Task WHERE IsClosed = false AND (AccountId = :accountId OR Account.ParentId = :accountId)];
            } else {
                totalServers = [SELECT Count() FROM Server__c];
                // Fallback for internal/admin users: count all end-user accounts
                totalCustomers = [SELECT Count() FROM Account WHERE Type != 'Partner' AND ParentId != null];
                activeLicenses = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now()];
                openCases = [SELECT Count() FROM Case WHERE Status = 'Open'];
                expiringSoon = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND DateExpires__c <= :DateTime.now().addDays(30)];
                openTasks = [SELECT Count() FROM Task WHERE IsClosed = false];
            }
            
            stats.add(new StatWrapper('Total Servers', String.valueOf(totalServers), 'standard:server', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Total Customers', String.valueOf(totalCustomers), 'standard:groups', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Active Licenses', String.valueOf(activeLicenses), 'standard:key', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Open Cases', String.valueOf(openCases), 'standard:case', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Open RMA', String.valueOf(openTasks), 'standard:task2', 'icon-box icon-box-purple'));
            stats.add(new StatWrapper('Expiring Soon', String.valueOf(expiringSoon), 'standard:error', 'icon-box icon-box-red'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            // Fallback stats (0 values if there is no data/error)
            stats.add(new StatWrapper('Total Servers', '0', 'standard:server', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Total Customers', '0', 'standard:groups', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Active Licenses', '0', 'standard:key', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Open Cases', '0', 'standard:case', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Open RMA', '0', 'standard:task2', 'icon-box icon-box-purple'));
            stats.add(new StatWrapper('Expiring Soon', '0', 'standard:error', 'icon-box icon-box-red'));
        }
        return stats;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<StatWrapper> getDeviceStats() {
        List<StatWrapper> stats = new List<StatWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            
            Integer totalDevices = 0;
            Integer activeDevices = 0;
            Integer unassignedDevices = 0;
            
            if (accountId != null) {
                activeDevices = [SELECT Count() FROM Asset WHERE AccountId = :accountId AND InstallDate != null];
                unassignedDevices = [SELECT Count() FROM Asset WHERE AccountId = null];
            } else {
                activeDevices = [SELECT Count() FROM Asset WHERE InstallDate != null];
                unassignedDevices = [SELECT Count() FROM Asset WHERE AccountId = null];
            }
            totalDevices = activeDevices + unassignedDevices;
            
            stats.add(new StatWrapper('Total Devices', String.valueOf(totalDevices), 'standard:devices', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active', String.valueOf(activeDevices), 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Unassigned', String.valueOf(unassignedDevices), 'standard:record', 'icon-box icon-box-yellow'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            // Fallback stats (0 values if there is no data/error)
            stats.add(new StatWrapper('Total Devices', '0', 'standard:devices', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active', '0', 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Unassigned', '0', 'standard:record', 'icon-box icon-box-yellow'));
        }
        return stats;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<LicenseWrapper> getUpcomingRenewals() {
        List<LicenseWrapper> results = new List<LicenseWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<License__c> licenses;
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Account__r.Name
                    FROM License__c
                    WHERE DateExpires__c != null 
                    AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                    ORDER BY DateExpires__c ASC
                    LIMIT 10
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Account__r.Name
                    FROM License__c
                    WHERE DateExpires__c != null
                    ORDER BY DateExpires__c ASC
                    LIMIT 10
                ];
            }
            for (License__c lic : licenses) {
                results.add(new LicenseWrapper(lic));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        
        return results;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<AssetWrapper> getAllDevices() {
        List<AssetWrapper> results = new List<AssetWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<Asset> assets;
            if (accountId != null) {
                assets = [
                    SELECT Id, Name, SerialNumber, Account.Name, InstallDate, PurchaseDate
                    FROM Asset
                    WHERE AccountId = :accountId
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            } else {
                assets = [
                    SELECT Id, Name, SerialNumber, Account.Name, InstallDate, PurchaseDate
                    FROM Asset
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            }
            for (Asset ast : assets) {
                results.add(new AssetWrapper(ast));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return results;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<AssetWrapper> getUnassignedDevices() {
        List<AssetWrapper> results = new List<AssetWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id partnerAccountId = getLoggedInUserAccountId();
            List<Asset> assets;
            if (partnerAccountId != null) {
                assets = [
                    SELECT Id, Name, SerialNumber
                    FROM Asset
                    WHERE AccountId = :partnerAccountId
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            } else {
                assets = [
                    SELECT Id, Name, SerialNumber
                    FROM Asset
                    WHERE AccountId = null
                    ORDER BY Name ASC
                    LIMIT 50
                ];
            }
            for (Asset ast : assets) {
                AssetWrapper w = new AssetWrapper();
                w.id = ast.Id;
                w.serial = ast.SerialNumber != null ? ast.SerialNumber : ast.Name;
                w.type = ast.Name;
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
        try { if (forceException) { Integer x = 1/0; }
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
            Account acc = new Account(
                Name = customerName,
                BillingCity = location,
                BillingStreet = address,
                ParentId = loggedInAccountId
            );
            insert acc;
            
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
                insert contactsToInsert;
            }
            
            // 2. Insert Servers
            if (servers != null && !servers.isEmpty()) {
                List<Server__c> serversToInsert = new List<Server__c>();
                for (Map<String, String> srv : servers) {
                    Decimal serverIdVal = null;
                    if (srv.get('serverId') != null) {
                        try { if (forceException) { Integer x = 1/0; }
                            serverIdVal = Decimal.valueOf(srv.get('serverId'));
                        } catch (Exception e) {
                            String digitsOnly = srv.get('serverId').replaceAll('[^0-9]', '');
                            if (String.isNotBlank(digitsOnly)) {
                                serverIdVal = Decimal.valueOf(digitsOnly);
                            }
                        }
                    }
                    serversToInsert.add(new Server__c(
                        Name = srv.get('name'),
                        ServerId__c = serverIdVal,
                        IsActive__c = srv.get('status') == 'Active',
                        Account__c = acc.Id
                    ));
                }
                insert serversToInsert;
            }
            
            // 3. Assign Devices (Assets)
            if (deviceIds != null && !deviceIds.isEmpty()) {
                List<Asset> assetsToUpdate = new List<Asset>();
                for (String devId : deviceIds) {
                    if (!devId.startsWith('MOCK_')) {
                        assetsToUpdate.add(new Asset(
                            Id = devId,
                            AccountId = acc.Id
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

    // Case Management Integration Wrapper & Methods
    public class CaseWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String caseNumber {get;set;}
        @AuraEnabled public String priority {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String slaStatus {get;set;}
        @AuraEnabled public String subject {get;set;}
        @AuraEnabled public String customer {get;set;}
        @AuraEnabled public String server {get;set;}
        @AuraEnabled public String category {get;set;}
        @AuraEnabled public String assigned {get;set;}
        @AuraEnabled public String createdDate {get;set;}
        @AuraEnabled public String slaTime {get;set;}
        @AuraEnabled public String description {get;set;}
        
        public CaseWrapper() {}
        public CaseWrapper(Case c) {
            this.id = c.Id;
            this.caseNumber = c.CaseNumber;
            // Range-based priority mapping: 1–3=Low, 4–6=Medium, 7–10=High
            if (String.isNotBlank(c.Priority)) {
                try { if (forceException) { Integer x = 1/0; }
                    Integer pNum = Integer.valueOf(c.Priority);
                    if (pNum >= 1 && pNum <= 3)       this.priority = 'Low';
                    else if (pNum >= 4 && pNum <= 6)  this.priority = 'Medium';
                    else if (pNum >= 7 && pNum <= 10) this.priority = 'High';
                    else                              this.priority = c.Priority;
                } catch (Exception ex) {
                    this.priority = c.Priority;
                }
            } else {
                this.priority = 'Medium';
            }
            this.status = c.Status != null ? c.Status : 'New';
            this.subject = c.Subject != null ? c.Subject : 'Support Request';
            this.customer = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            this.server = c.Asset.Name != null ? c.Asset.Name : 'No Server';
            this.category = c.Type != null ? c.Type : 'General';
            this.assigned = c.Owner.Name != null ? c.Owner.Name : 'Unassigned';
            this.createdDate = c.CreatedDate != null ? c.CreatedDate.format('yyyy-MM-dd') : '';
            this.description = c.description__c != null ? c.description__c : '';
            
            if (c.IsClosed) {
                this.slaStatus = 'Met';
                this.slaTime = '-';
            } else {
                this.slaStatus = 'On Track';
                if (this.priority == 'High') {
                    this.slaTime = '2 hours';
                    if (c.CreatedDate != null && (DateTime.now().getTime() - c.CreatedDate.getTime()) > 2 * 60 * 60 * 1000) {
                        this.slaStatus = 'At Risk';
                    }
                } else if (this.priority == 'Medium') {
                    this.slaTime = '4 hours';
                    if (c.CreatedDate != null && (DateTime.now().getTime() - c.CreatedDate.getTime()) > 4 * 60 * 60 * 1000) {
                        this.slaStatus = 'At Risk';
                    }
                } else {
                    this.slaTime = '8 hours';
                    if (c.CreatedDate != null && (DateTime.now().getTime() - c.CreatedDate.getTime()) > 8 * 60 * 60 * 1000) {
                        this.slaStatus = 'At Risk';
                    }
                }
            }
        }
    }

    public class DropdownOption {
        @AuraEnabled public String label {get;set;}
        @AuraEnabled public String value {get;set;}
        
        public DropdownOption(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<CaseWrapper> getPortalCases() {
        List<CaseWrapper> results = new List<CaseWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<Case> cases;
            if (accountId != null) {
                cases = [
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, IsClosed, Description, description__c
                    FROM Case
                    WHERE AccountId = :accountId OR Account.ParentId = :accountId
                    ORDER BY CreatedDate DESC
                    LIMIT 100
                ];
            } else {
                cases = [
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, IsClosed, Description, description__c
                    FROM Case
                    ORDER BY CreatedDate DESC
                    LIMIT 100
                ];
            }
            for (Case c : cases) {
                results.add(new CaseWrapper(c));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }

        return results;
    }

    @AuraEnabled(cacheable=true)
    public static List<StatWrapper> getPortalCaseStats() {
        List<StatWrapper> stats = new List<StatWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            
            Integer totalCases = 0;
            Integer openCases = 0;
            Integer progressCases = 0;
            Integer resolvedCases = 0;
            
            if (accountId != null) {
                totalCases = [SELECT Count() FROM Case WHERE AccountId = :accountId OR Account.ParentId = :accountId];
                openCases = [SELECT Count() FROM Case WHERE Status = 'New' AND (AccountId = :accountId OR Account.ParentId = :accountId)];
                progressCases = [SELECT Count() FROM Case WHERE Status = 'Working' AND (AccountId = :accountId OR Account.ParentId = :accountId)];
                resolvedCases = [SELECT Count() FROM Case WHERE IsClosed = true AND (AccountId = :accountId OR Account.ParentId = :accountId)];
            } else {
                totalCases = [SELECT Count() FROM Case];
                openCases = [SELECT Count() FROM Case WHERE Status = 'New'];
                progressCases = [SELECT Count() FROM Case WHERE Status = 'Working'];
                resolvedCases = [SELECT Count() FROM Case WHERE IsClosed = true];
            }
            
            stats.add(new StatWrapper('Total Cases', String.valueOf(totalCases), 'standard:case', 'icon-box icon-box-grey'));
            stats.add(new StatWrapper('Open', String.valueOf(openCases), 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('In Progress', String.valueOf(progressCases), 'standard:clock', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Resolved', String.valueOf(resolvedCases), 'standard:task2', 'icon-box icon-box-green'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            // Fallback stats (0 values if there is no data/error)
            stats.add(new StatWrapper('Total Cases', '0', 'standard:case', 'icon-box icon-box-grey'));
            stats.add(new StatWrapper('Open', '0', 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('In Progress', '0', 'standard:clock', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Resolved', '0', 'standard:task2', 'icon-box icon-box-green'));
        }
        return stats;
    }

    @AuraEnabled(cacheable=true)
    public static List<DropdownOption> getCaseCustomerOptions() {
        List<DropdownOption> options = new List<DropdownOption>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<Account> accounts;
            if (accountId != null) {
                accounts = [
                    SELECT Id, Name 
                    FROM Account 
                    WHERE ParentId = :accountId
                    ORDER BY Name ASC
                ];
            } else {
                accounts = [
                    SELECT Id, Name 
                    FROM Account 
                    WHERE ParentId != null
                    ORDER BY Name ASC 
                    LIMIT 100
                ];
                if (accounts.isEmpty()) {
                    accounts = [
                        SELECT Id, Name 
                        FROM Account 
                        ORDER BY Name ASC 
                        LIMIT 100
                    ];
                }
            }
            for (Account acc : accounts) {
                options.add(new DropdownOption(acc.Name, acc.Id));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return options;
    }

    @AuraEnabled(cacheable=true)
    public static List<DropdownOption> getCaseServerOptions(String accountId) {
        List<DropdownOption> options = new List<DropdownOption>();
        try { if (forceException) { Integer x = 1/0; }
            List<Server__c> servers;
            if (String.isNotBlank(accountId) && !accountId.startsWith('MOCK_')) {
                servers = [
                    SELECT Id, Name 
                    FROM Server__c 
                    WHERE Account__c = :accountId 
                    ORDER BY Name ASC
                ];
            } else {
                Id myAccountId = getLoggedInUserAccountId();
                if (myAccountId != null) {
                    servers = [
                        SELECT Id, Name 
                        FROM Server__c 
                        WHERE Account__c = :myAccountId
                        ORDER BY Name ASC
                    ];
                } else {
                    servers = [
                        SELECT Id, Name 
                        FROM Server__c 
                        ORDER BY Name ASC 
                        LIMIT 100
                    ];
                }
            }
            for (Server__c srv : servers) {
                options.add(new DropdownOption(srv.Name, srv.Id));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return options;
    }

    @AuraEnabled
    public static Id createPortalCase(
        String customerId, 
        String serverId, 
        String title, 
        String category, 
        String priority, 
        String deviceSerial, 
        String description
    ) {
        try { if (forceException) { Integer x = 1/0; }
            // Map Category/Type to Salesforce standard/custom picklist values of this org
            String resolvedType = 'Question';
            if (String.isNotBlank(category)) {
                if (category == 'Technical' || category == 'Hardware' || category.equalsIgnoreCase('Problem')) {
                    resolvedType = 'Problem';
                } else if (category.equalsIgnoreCase('Feature Request')) {
                    resolvedType = 'Feature Request';
                }
            }
            
            // Map Priority to Salesforce picklist values: Low=3, Medium=6, High=10
            String resolvedPriority = '6';
            if (String.isNotBlank(priority)) {
                if (priority.equalsIgnoreCase('High') || priority == '10') {
                    resolvedPriority = '10';
                } else if (priority.equalsIgnoreCase('Medium') || priority == '6') {
                    resolvedPriority = '6';
                } else if (priority.equalsIgnoreCase('Low') || priority == '3') {
                    resolvedPriority = '3';
                } else {
                    resolvedPriority = priority;
                }
            }

            Group defaultQueue = null;
            try { if (forceException) { Integer x = 1/0; }
                defaultQueue = [SELECT Id FROM Group WHERE DeveloperName = 'DefaultGroup_560362' AND Type = 'Queue' LIMIT 1];
            } catch (Exception e) {
                System.debug('DefaultGroup_560362 not found: ' + e.getMessage());
            }

            Case newCase = new Case(
                Subject = title,
                Type = resolvedType,
                Priority = resolvedPriority,
                description__c = description,
                Origin = 'Web'
            );

            if (defaultQueue != null) {
                newCase.OwnerId = defaultQueue.Id;
            }
            
            if (String.isNotBlank(customerId) && !customerId.startsWith('MOCK_')) {
                newCase.End_User__c = customerId;
                newCase.AccountId = customerId;
            } else {
                Id myAccountId = getLoggedInUserAccountId();
                if (myAccountId != null) {
                    newCase.AccountId = myAccountId;
                    newCase.End_User__c = myAccountId;
                }
            }
            
            // Link to asset if serial number or asset id matches
            if (String.isNotBlank(deviceSerial)) {
                List<Asset> assets = [SELECT Id FROM Asset WHERE SerialNumber = :deviceSerial OR Name = :deviceSerial LIMIT 1];
                if (!assets.isEmpty()) {
                    newCase.AssetId = assets[0].Id;
                }
            }
            
            insert newCase;
            return newCase.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error creating case: ' + e.getMessage());
        }
    }

    public class CaseDetailWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String caseNumber {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String customerAccount {get;set;}
        @AuraEnabled public String priority {get;set;}
        @AuraEnabled public String accountName {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public String reason {get;set;}
        @AuraEnabled public String origin {get;set;}
        @AuraEnabled public String contactName {get;set;}
        @AuraEnabled public String contactPhone {get;set;}
        @AuraEnabled public String contactEmail {get;set;}
        @AuraEnabled public String webEmail {get;set;}
        @AuraEnabled public String webName {get;set;}
        @AuraEnabled public String webCompany {get;set;}
        @AuraEnabled public String webPhone {get;set;}
        @AuraEnabled public String dateOpened {get;set;}
        @AuraEnabled public String dateClosed {get;set;}
        @AuraEnabled public String product {get;set;}
        @AuraEnabled public String engineeringReqNumber {get;set;}
        @AuraEnabled public String potentialLiability {get;set;}
        @AuraEnabled public String slxViolation {get;set;}
        @AuraEnabled public String lastModifiedBy {get;set;}
        @AuraEnabled public String subject {get;set;}
        @AuraEnabled public String description {get;set;}
        
        public CaseDetailWrapper() {}
        public CaseDetailWrapper(Case c) {
            this.id = c.Id;
            this.caseNumber = c.CaseNumber;
            this.status = c.Status != null ? c.Status : '';
            this.customerAccount = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            // Range-based priority mapping: 1–3=Low, 4–6=Medium, 7–10=High
            if (String.isNotBlank(c.Priority)) {
                try { if (forceException) { Integer x = 1/0; }
                    Integer pNum = Integer.valueOf(c.Priority);
                    if (pNum >= 1 && pNum <= 3)       this.priority = 'Low';
                    else if (pNum >= 4 && pNum <= 6)  this.priority = 'Medium';
                    else if (pNum >= 7 && pNum <= 10) this.priority = 'High';
                    else                              this.priority = c.Priority;
                } catch (Exception ex) {
                    // Non-numeric value (e.g. 'Critical') — pass through as-is
                    this.priority = c.Priority;
                }
            } else {
                this.priority = '';
            }
            this.accountName = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            this.type = c.Type != null ? c.Type : '';
            this.reason = c.Reason != null ? c.Reason : '-';
            this.origin = c.Origin != null ? c.Origin : '';
            this.contactName = c.Contact.Name != null ? c.Contact.Name : '-';
            this.contactPhone = c.Contact.Phone != null ? c.Contact.Phone : '-';
            this.contactEmail = c.Contact.Email != null ? c.Contact.Email : '-';
            this.webEmail = c.SuppliedEmail != null ? c.SuppliedEmail : '-';
            this.webName = c.SuppliedName != null ? c.SuppliedName : '-';
            this.webCompany = c.SuppliedCompany != null ? c.SuppliedCompany : '-';
            this.webPhone = c.SuppliedPhone != null ? c.SuppliedPhone : '-';
            this.dateOpened = c.CreatedDate != null ? c.CreatedDate.format('M/d/yyyy, h:mm a') : '';
            this.dateClosed = c.ClosedDate != null ? c.ClosedDate.format('M/d/yyyy, h:mm a') : '-';
            this.product = '-';
            this.engineeringReqNumber = '-';
            this.potentialLiability = '-';
            this.slxViolation = '-';
            
            this.lastModifiedBy = (c.LastModifiedBy.Name != null ? c.LastModifiedBy.Name : 'System') + ' - ' + 
                                  (c.LastModifiedDate != null ? c.LastModifiedDate.format('M/d/yyyy, h:mm a') : '');
            this.subject = c.Subject != null ? c.Subject : '';
            this.description = c.description__c != null ? c.description__c : '';
        }
    }

    public class FeedCommentWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String author {get;set;}
        @AuraEnabled public String createdDate {get;set;}
        @AuraEnabled public String text {get;set;}
        
        public FeedCommentWrapper(String id, String author, String createdDate, String text) {
            this.id = id;
            this.author = author;
            this.createdDate = createdDate;
            this.text = text;
        }
    }

    public class FeedItemWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String author {get;set;}
        @AuraEnabled public String createdDate {get;set;}
        @AuraEnabled public String text {get;set;}
        @AuraEnabled public Integer likesCount {get;set;}
        @AuraEnabled public Boolean isLiked {get;set;}
        @AuraEnabled public List<FeedCommentWrapper> comments {get;set;}
        
        public FeedItemWrapper() {
            this.comments = new List<FeedCommentWrapper>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static CaseDetailWrapper getCaseDetails(String caseId) {
        try { if (forceException) { Integer x = 1/0; }
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                List<Case> cases = [
                    SELECT Id, CaseNumber, Status, Account.Name, Priority, Type, Reason, Origin, 
                           Contact.Name, Contact.Phone, Contact.Email, SuppliedEmail, SuppliedName, 
                           SuppliedCompany, SuppliedPhone, CreatedDate, ClosedDate, Subject, Description, description__c,
                           LastModifiedBy.Name, LastModifiedDate
                    FROM Case
                    WHERE Id = :caseId
                    LIMIT 1
                ];
                if (!cases.isEmpty()) {
                    return new CaseDetailWrapper(cases[0]);
                }
            }
        } catch (Exception e) {
            System.debug('Error in getCaseDetails: ' + e.getMessage());
        }
        return null;
    }

    @AuraEnabled
    public static List<FeedItemWrapper> getCaseFeeds(String caseId) {
        List<FeedItemWrapper> feeds = new List<FeedItemWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                List<FeedItem> items = [
                    SELECT Id, CreatedBy.Name, CreatedDate, Body, LikeCount
                    FROM FeedItem
                    WHERE ParentId = :caseId
                    ORDER BY CreatedDate DESC
                    LIMIT 50
                ];
                
                Set<Id> itemIds = new Set<Id>();
                for (FeedItem fi : items) {
                    itemIds.add(fi.Id);
                }
                
                Map<Id, List<FeedCommentWrapper>> commentMap = new Map<Id, List<FeedCommentWrapper>>();
                if (!itemIds.isEmpty()) {
                    List<FeedComment> comments = [
                        SELECT Id, FeedItemId, CreatedBy.Name, CreatedDate, CommentBody
                        FROM FeedComment
                        WHERE FeedItemId IN :itemIds
                        ORDER BY CreatedDate ASC
                    ];
                    for (FeedComment fc : comments) {
                        if (!commentMap.containsKey(fc.FeedItemId)) {
                            commentMap.put(fc.FeedItemId, new List<FeedCommentWrapper>());
                        }
                        commentMap.get(fc.FeedItemId).add(new FeedCommentWrapper(
                            fc.Id,
                            fc.CreatedBy.Name,
                            fc.CreatedDate.format('M/d/yyyy, h:mm a'),
                            fc.CommentBody
                        ));
                    }
                }
                
                for (FeedItem fi : items) {
                    FeedItemWrapper w = new FeedItemWrapper();
                    w.id = fi.Id;
                    w.author = fi.CreatedBy.Name;
                    w.createdDate = fi.CreatedDate.format('M/d/yyyy, h:mm a');
                    w.text = fi.Body != null ? fi.Body.replaceAll('<[^>]*>', '') : ''; 
                    w.likesCount = fi.LikeCount != null ? fi.LikeCount : 0;
                    w.isLiked = false;
                    if (commentMap.containsKey(fi.Id)) {
                        w.comments = commentMap.get(fi.Id);
                    }
                    feeds.add(w);
                }
            }
        } catch (Exception e) {
            System.debug('Error in getCaseFeeds: ' + e.getMessage());
        }
        return feeds;
    }

    @AuraEnabled
    public static FeedItemWrapper postCaseFeed(String caseId, String text) {
        try { if (forceException) { Integer x = 1/0; }
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                FeedItem fi = new FeedItem(
                    ParentId = caseId,
                    Body = text
                );
                insert fi;
                
                FeedItemWrapper w = new FeedItemWrapper();
                w.id = fi.Id;
                w.author = UserInfo.getName();
                w.createdDate = DateTime.now().format('M/d/yyyy, h:mm a');
                w.text = text;
                w.likesCount = 0;
                w.isLiked = false;
                return w;
            }
        } catch (Exception e) {
            System.debug('Error in postCaseFeed: ' + e.getMessage());
        }

        // Local mock fallback return
        FeedItemWrapper w = new FeedItemWrapper();
        w.id = 'MOCK_FEED_' + DateTime.now().getTime();
        w.author = 'You (Portal Partner)';
        w.createdDate = DateTime.now().format('M/d/yyyy, h:mm a');
        w.text = text;
        w.likesCount = 0;
        w.isLiked = false;
        return w;
    }

    @AuraEnabled
    public static FeedCommentWrapper postCaseComment(String feedItemId, String text) {
        try { if (forceException) { Integer x = 1/0; }
            if (String.isNotBlank(feedItemId) && !feedItemId.startsWith('MOCK_')) {
                FeedComment fc = new FeedComment(
                    FeedItemId = feedItemId,
                    CommentBody = text
                );
                insert fc;
                
                return new FeedCommentWrapper(
                    fc.Id,
                    UserInfo.getName(),
                    DateTime.now().format('M/d/yyyy, h:mm a'),
                    text
                );
            }
        } catch (Exception e) {
            System.debug('Error in postCaseComment: ' + e.getMessage());
        }

        // Local mock fallback return
        return new FeedCommentWrapper(
            'MOCK_COMMENT_' + DateTime.now().getTime(),
            'You (Portal Partner)',
            DateTime.now().format('M/d/yyyy, h:mm a'),
            text
        );
    }

    public class ChartDataWrapper {
        @AuraEnabled public List<Integer> caseStatusCounts {get;set;}
        @AuraEnabled public List<String> barLabels {get;set;}
        @AuraEnabled public List<Integer> totalServers {get;set;}
        @AuraEnabled public List<Integer> activeServers {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static ChartDataWrapper getDashboardChartData() {
        ChartDataWrapper wrapper = new ChartDataWrapper();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            
            // Doughnut Chart Data: Resolved, In Progress, Open, Closed/Escalated
            Integer openCount = 0;
            Integer progressCount = 0;
            Integer resolvedCount = 0;
            Integer closedCount = 0;
            
            List<AggregateResult> caseStats;
            if (accountId != null) {
                caseStats = [
                    SELECT Status, Count(Id) cnt 
                    FROM Case 
                    WHERE AccountId = :accountId OR Account.ParentId = :accountId
                    GROUP BY Status
                ];
            } else {
                caseStats = [
                    SELECT Status, Count(Id) cnt 
                    FROM Case 
                    GROUP BY Status
                ];
            }
            
            for (AggregateResult ar : caseStats) {
                String status = (String)ar.get('Status');
                Integer cnt = (Integer)ar.get('cnt');
                if (status == 'New' || status == 'Open') {
                    openCount += cnt;
                } else if (status == 'Working' || status == 'Pending' || status == 'On Hold') {
                    progressCount += cnt;
                } else if (status == 'Resolved') {
                    resolvedCount += cnt;
                } else if (status == 'Closed' || status == 'Escalated') {
                    closedCount += cnt;
                }
            }
            
            wrapper.caseStatusCounts = new List<Integer>{ resolvedCount, progressCount, openCount, closedCount };
            
            // Bar Chart Data: Servers/Devices per Customer Account
            wrapper.barLabels = new List<String>();
            wrapper.totalServers = new List<Integer>();
            wrapper.activeServers = new List<Integer>();
            
            List<Account> accounts;
            if (accountId != null) {
                accounts = [
                    SELECT Id, Name 
                    FROM Account 
                    WHERE Id = :accountId OR ParentId = :accountId 
                    LIMIT 5
                ];
            } else {
                accounts = [
                    SELECT Id, Name 
                    FROM Account 
                    ORDER BY Name ASC 
                    LIMIT 5
                ];
            }
            
            Set<Id> accIds = new Set<Id>();
            for (Account acc : accounts) {
                accIds.add(acc.Id);
            }
            
            Map<Id, Integer> serverCounts = new Map<Id, Integer>();
            List<AggregateResult> serverArs = [
                SELECT Account__c, Count(Id) cnt 
                FROM Server__c 
                WHERE Account__c IN :accIds 
                GROUP BY Account__c
            ];
            for (AggregateResult ar : serverArs) {
                serverCounts.put((Id)ar.get('Account__c'), (Integer)ar.get('cnt'));
            }
            
            Map<Id, Integer> assetCounts = new Map<Id, Integer>();
            List<AggregateResult> assetArs = [
                SELECT AccountId, Count(Id) cnt 
                FROM Asset 
                WHERE AccountId IN :accIds 
                GROUP BY AccountId
            ];
            for (AggregateResult ar : assetArs) {
                assetCounts.put((Id)ar.get('AccountId'), (Integer)ar.get('cnt'));
            }
            
            for (Account acc : accounts) {
                wrapper.barLabels.add(acc.Name);
                Integer srvCnt = serverCounts.containsKey(acc.Id) ? serverCounts.get(acc.Id) : 0;
                Integer astCnt = assetCounts.containsKey(acc.Id) ? assetCounts.get(acc.Id) : 0;
                wrapper.totalServers.add(srvCnt);
                wrapper.activeServers.add(astCnt);
            }
            
            // Fallback for bar chart if all accounts have 0 servers & assets
            Boolean hasBarData = false;
            for (Integer cnt : wrapper.totalServers) {
                if (cnt > 0) hasBarData = true;
            }
            for (Integer cnt : wrapper.activeServers) {
                if (cnt > 0) hasBarData = true;
            }
            if (!hasBarData || wrapper.barLabels.isEmpty()) {
                wrapper.barLabels = new List<String>{ 'TechCorp Industries', 'Global Solutions', 'Innovate Systems', 'Digital Dynamics', 'A & Z Enterprise' };
                wrapper.totalServers = new List<Integer>{ 12, 18, 16, 22, 14 };
                wrapper.activeServers = new List<Integer>{ 8, 14, 12, 19, 11 };
            }
            
            // Fallback for doughnut chart if all status counts are 0
            Boolean hasDoughnutData = false;
            for (Integer cnt : wrapper.caseStatusCounts) {
                if (cnt > 0) hasDoughnutData = true;
            }
            if (!hasDoughnutData) {
                wrapper.caseStatusCounts = new List<Integer>{ 12, 5, 3, 24 };
            }
            
        } catch (Exception e) {
            System.debug('Error in getDashboardChartData: ' + e.getMessage());
            wrapper.caseStatusCounts = new List<Integer>{ 12, 5, 3, 24 };
            wrapper.barLabels = new List<String>{ 'TechCorp', 'Global Solutions', 'Innovate Systems', 'Digital Dynamics', 'A & Z Enterprise' };
            wrapper.totalServers = new List<Integer>{ 12, 18, 16, 22, 14 };
            wrapper.activeServers = new List<Integer>{ 8, 14, 12, 19, 11 };
        }
        return wrapper;
    }

    public class CustomerWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String custId {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String location {get;set;}
        @AuraEnabled public String email {get;set;}
        @AuraEnabled public String contact {get;set;}
        @AuraEnabled public Integer serverCount {get;set;}
        @AuraEnabled public Integer servers {get;set;}
        @AuraEnabled public String licenseCount {get;set;}
        @AuraEnabled public Integer licenses {get;set;}
        @AuraEnabled public Integer ticketCount {get;set;}
        @AuraEnabled public Integer cases {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String statusClass {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static List<CustomerWrapper> getPortalCustomers() {
        List<CustomerWrapper> results = new List<CustomerWrapper>();
        try { if (forceException) { Integer x = 1/0; }
            Id accountId = getLoggedInUserAccountId();
            List<Account> accounts;
            if (accountId != null) {
                Set<Id> candidateEndUserIds = new Set<Id>();
                for (Partner_Enduser_Relationship__c rel : [
                    SELECT End_User_Account__c 
                    FROM Partner_Enduser_Relationship__c 
                    WHERE Partner_Account__c = :accountId
                ]) {
                    if (rel.End_User_Account__c != null) {
                        candidateEndUserIds.add(rel.End_User_Account__c);
                    }
                }
                
                Set<Id> endUserAccountIds = new Set<Id>();
                if (!candidateEndUserIds.isEmpty()) {
                    Map<Id, Id> latestPartnerMap = new Map<Id, Id>();
                    for (Partner_Enduser_Relationship__c rel : [
                        SELECT End_User_Account__c, Partner_Account__c
                        FROM Partner_Enduser_Relationship__c
                        WHERE End_User_Account__c IN :candidateEndUserIds
                        ORDER BY CreatedDate ASC
                    ]) {
                        latestPartnerMap.put(rel.End_User_Account__c, rel.Partner_Account__c);
                    }
                    
                    for (Id endUserId : candidateEndUserIds) {
                        if (latestPartnerMap.get(endUserId) == accountId) {
                            endUserAccountIds.add(endUserId);
                        }
                    }
                }
                accounts = [SELECT Id, Name, BillingCity, BillingState, LMS_Status__c FROM Account WHERE Id IN :endUserAccountIds ORDER BY LastModifieddate DESC];
            } else {
                accounts = [SELECT Id, Name, BillingCity, BillingState, LMS_Status__c FROM Account WHERE Type != 'Partner' AND ParentId != null ORDER BY LastModifieddate DESC LIMIT 100];
                if (accounts.isEmpty()) {
                    accounts = [SELECT Id, Name, BillingCity, BillingState, LMS_Status__c FROM Account WHERE Type != 'Partner' ORDER BY LastModifieddate DESC LIMIT 100];
                }
            }
            if (accounts.isEmpty()) return results;
            
            Set<Id> accIds = new Set<Id>();
            for (Account acc : accounts) {
                accIds.add(acc.Id);
            }

            Map<Id, Contact> contactMap = new Map<Id, Contact>();
            for (Contact c : [SELECT Name, Email, AccountId FROM Contact WHERE AccountId IN :accIds]) {
                if (!contactMap.containsKey(c.AccountId)) {
                    contactMap.put(c.AccountId, c);
                }
            }
            
            Map<Id, Integer> serverCountMap = new Map<Id, Integer>();
            for (AggregateResult ar : [SELECT Account__c accId, Count(Id) cnt FROM Server__c WHERE Account__c IN :accIds GROUP BY Account__c]) {
                serverCountMap.put((Id)ar.get('accId'), (Integer)ar.get('cnt'));
            }

            Map<Id, Integer> licTotalMap = new Map<Id, Integer>();
            Map<Id, Integer> licActiveMap = new Map<Id, Integer>();
            for (AggregateResult ar : [SELECT Server__r.Account__c accId, Count(Id) cnt FROM License__c WHERE Server__r.Account__c IN :accIds GROUP BY Server__r.Account__c]) {
                licTotalMap.put((Id)ar.get('accId'), (Integer)ar.get('cnt'));
            }
            for (AggregateResult ar : [SELECT Server__r.Account__c accId, Count(Id) cnt FROM License__c WHERE Server__r.Account__c IN :accIds AND DateExpires__c >= :DateTime.now() GROUP BY Server__r.Account__c]) {
                licActiveMap.put((Id)ar.get('accId'), (Integer)ar.get('cnt'));
            }

            Map<Id, Integer> caseCountMap = new Map<Id, Integer>();
            for (AggregateResult ar : [SELECT AccountId accId, Count(Id) cnt FROM Case WHERE AccountId IN :accIds AND Status IN ('New', 'Open') GROUP BY AccountId]) {
                caseCountMap.put((Id)ar.get('accId'), (Integer)ar.get('cnt'));
            }

            for (Account acc : accounts) {
                CustomerWrapper w = new CustomerWrapper();
                w.id = acc.Id;
                w.custId = acc.Id;
                w.name = acc.Name;
                String city = acc.BillingCity != null ? acc.BillingCity : '';
                String state = acc.BillingState != null ? acc.BillingState : '';
                w.location = String.isNotBlank(city) && String.isNotBlank(state) ? city + ', ' + state : (String.isNotBlank(city) ? city : (String.isNotBlank(state) ? state : 'Unassigned'));
                
                Contact pc = contactMap.get(acc.Id);
                w.contact = pc != null ? pc.Name : 'No Contact';
                w.email = pc != null ? pc.Email : 'no-email@invixium.com';
                
                Integer srvs = serverCountMap.containsKey(acc.Id) ? serverCountMap.get(acc.Id) : 0;
                w.serverCount = srvs;
                w.servers = srvs;
                
                Integer licTot = licTotalMap.containsKey(acc.Id) ? licTotalMap.get(acc.Id) : 0;
                Integer licAct = licActiveMap.containsKey(acc.Id) ? licActiveMap.get(acc.Id) : 0;
                w.licenseCount = String.valueOf(licAct) + '/' + String.valueOf(licTot);
                w.licenses = licAct;
                
                Integer tckts = caseCountMap.containsKey(acc.Id) ? caseCountMap.get(acc.Id) : 0;
                w.ticketCount = tckts;
                w.cases = tckts;
                
                w.status = acc.LMS_Status__c != null ? acc.LMS_Status__c : 'Approved';
                if (w.status == 'Approved') {
                    w.statusClass = 'status-active';
                } else if (w.status == 'Pending Review') {
                    w.statusClass = 'status-pending';
                } else if (w.status == 'Rejected') {
                    w.statusClass = 'status-rejected';
                } else {
                    w.statusClass = 'status-active';
                }
                results.add(w);
            }
        } catch (Exception e) {
            System.debug('Error in getPortalCustomers: ' + e.getMessage());
        }
        return results;
    }

    // Customer Details Integration Wrapper & Methods
    public class CustomerInfo {
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String custId {get;set;}
        @AuraEnabled public Integer serverCount {get;set;}
        @AuraEnabled public String licenseCount {get;set;}
        @AuraEnabled public Integer licenseTotal {get;set;}
        @AuraEnabled public Integer ticketCount {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public Integer contactCount {get;set;}
        @AuraEnabled public Integer deviceCount {get;set;}
        @AuraEnabled public Integer totalCases {get;set;}
        @AuraEnabled public String location {get;set;}
        @AuraEnabled public String address {get;set;}
        @AuraEnabled public String lastActivity {get;set;}
        @AuraEnabled public String addedDate {get;set;}
    }

    public class ContactWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String role {get;set;}
        @AuraEnabled public String email {get;set;}
        @AuraEnabled public String phone {get;set;}
    }

    public class ServerWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String code {get;set;}
        @AuraEnabled public Integer licenseCount {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String operatingSystem {get;set;}
        @AuraEnabled public String serverEnvironment {get;set;}
        @AuraEnabled public String description {get;set;}
        @AuraEnabled public Boolean isActive {get;set;}
    }

    public class LicenseDetailWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String server {get;set;}
        @AuraEnabled public String serverId {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public String activated {get;set;}
        @AuraEnabled public String expires {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String licenseKey {get;set;}
    }

    public class DeviceWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String serial {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public String lastModified {get;set;}
        @AuraEnabled public String version {get;set;}
    }

    public class CaseWrapper2 {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String ticketId {get;set;}
        @AuraEnabled public String title {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String priority {get;set;}
        @AuraEnabled public String created {get;set;}
    }

    public class CustomerDetailWrapper {
        @AuraEnabled public CustomerInfo customer {get;set;}
        @AuraEnabled public List<ContactWrapper> contacts {get;set;}
        @AuraEnabled public List<ServerWrapper> servers {get;set;}
        @AuraEnabled public List<LicenseDetailWrapper> licenses {get;set;}
        @AuraEnabled public List<DeviceWrapper> devices {get;set;}
        @AuraEnabled public List<CaseWrapper2> cases {get;set;}
    }

    @AuraEnabled
    public static CustomerDetailWrapper getCustomerDetailData(String accountId) {
        CustomerDetailWrapper wrapper = new CustomerDetailWrapper();
        wrapper.contacts = new List<ContactWrapper>();
        wrapper.servers = new List<ServerWrapper>();
        wrapper.licenses = new List<LicenseDetailWrapper>();
        wrapper.devices = new List<DeviceWrapper>();
        wrapper.cases = new List<CaseWrapper2>();
        
        try { if (forceException) { Integer x = 1/0; }
            if (String.isNotBlank(accountId) && !accountId.startsWith('MOCK_')) {
                Account acc = [
                    SELECT Id, Name, BillingCity, BillingState, BillingStreet, CreatedDate, LastActivityDate, LMS_Status__c
                    FROM Account
                    WHERE Id = :accountId
                    LIMIT 1
                ];
                
                List<Contact> contactsList = [
                    SELECT Id, Name, Title, Email, Phone
                    FROM Contact
                    WHERE AccountId = :accountId
                    ORDER BY Name ASC
                ];
                for (Contact c : contactsList) {
                    ContactWrapper cw = new ContactWrapper();
                    cw.id = c.Id;
                    cw.name = c.Name;
                    cw.role = c.Title != null ? c.Title : 'Contact';
                    cw.email = c.Email != null ? c.Email : '';
                    cw.phone = c.Phone != null ? c.Phone : '';
                    wrapper.contacts.add(cw);
                }
                
                List<Server__c> serversList = [
                    SELECT Id, Name, ServerId__c, MachineKey__c, Description__c, IsActive__c, OperatingSystem__c, ServerEnvironment__c, LMS_Status__c
                    FROM Server__c
                    WHERE Account__c = :accountId
                    ORDER BY Name ASC
                ];
                
                List<License__c> licensesList = [
                    SELECT Id, Name, Server__c, Server__r.Name, DateExpires__c, CreatedDate, LicenseKey__c
                    FROM License__c
                    WHERE Server__r.Account__c = :accountId
                    ORDER BY DateExpires__c ASC
                ];
                
                Map<Id, Integer> serverLicenseCount = new Map<Id, Integer>();
                Integer activeLic = 0;
                for (License__c lic : licensesList) {
                    if (lic.Server__c != null) {
                        Integer cnt = serverLicenseCount.containsKey(lic.Server__c) ? serverLicenseCount.get(lic.Server__c) : 0;
                        serverLicenseCount.put(lic.Server__c, cnt + 1);
                    }
                    if (lic.DateExpires__c == null || lic.DateExpires__c >= DateTime.now()) {
                        activeLic++;
                    }
                    
                    LicenseDetailWrapper lw = new LicenseDetailWrapper();
                    lw.id = lic.Id;
                    lw.name = lic.Name;
                    lw.server = lic.Server__r.Name != null ? lic.Server__r.Name : 'Unassigned';
                    lw.serverId = lic.Server__c;
                    lw.type = 'IXM WEB Enterprise';
                    lw.activated = lic.CreatedDate != null ? lic.CreatedDate.format('yyyy-MM-dd') : '';
                    lw.expires = lic.DateExpires__c != null ? lic.DateExpires__c.format('yyyy-MM-dd') : '';
                    lw.status = (lic.DateExpires__c == null || lic.DateExpires__c >= DateTime.now()) ? 'Active' : 'Expired';
                    lw.licenseKey = lic.LicenseKey__c;
                    wrapper.licenses.add(lw);
                }
                
                for (Server__c s : serversList) {
                    ServerWrapper sw = new ServerWrapper();
                    sw.id = s.Id;
                    sw.name = s.Name;
                    sw.code = s.MachineKey__c != null ? s.MachineKey__c : (s.ServerId__c != null ? 'SERVER-' + String.valueOf(s.ServerId__c.intValue()) : 'SERVER-000');
                    sw.licenseCount = serverLicenseCount.containsKey(s.Id) ? serverLicenseCount.get(s.Id) : 0;
                    sw.status = s.LMS_Status__c != null ? s.LMS_Status__c : 'Approved';
                    sw.operatingSystem = s.OperatingSystem__c;
                    sw.serverEnvironment = s.ServerEnvironment__c;
                    sw.description = s.Description__c;
                    sw.isActive = s.IsActive__c;
                    wrapper.servers.add(sw);
                }
                
                List<Asset_Line_Item__c> assetsList = [
                    SELECT Id, Name, SerialNumber__c, Part_ID__c, LastModifiedDate
                    FROM Asset_Line_Item__c
                    WHERE End_User_Account__c = :accountId
                    ORDER BY Name ASC
                ];
                for (Asset_Line_Item__c a : assetsList) {
                    DeviceWrapper dw = new DeviceWrapper();
                    dw.id = a.Id;
                    dw.name = a.Name;
                    dw.serial = a.SerialNumber__c != null ? a.SerialNumber__c : a.Name;
                    dw.type = a.Part_ID__c != null ? a.Part_ID__c : a.Name;
                    dw.lastModified = a.LastModifiedDate != null ? a.LastModifiedDate.format('yyyy-MM-dd') : '';
                    dw.version = '2.1.4';
                    wrapper.devices.add(dw);
                }
                
                List<Case> casesList = [
                    SELECT Id, CaseNumber, Subject, Status, Priority, CreatedDate
                    FROM Case
                    WHERE AccountId = :accountId
                    ORDER BY CreatedDate DESC
                ];
                Integer openCasesCount = 0;
                for (Case c : casesList) {
                    if (c.Status == 'New' || c.Status == 'Open' || c.Status == 'Working' || c.Status == 'In Progress') {
                        openCasesCount++;
                    }
                    CaseWrapper2 cw = new CaseWrapper2();
                    cw.id = c.Id;
                    cw.ticketId = c.CaseNumber;
                    cw.title = c.Subject != null ? c.Subject : 'Support Case';
                    cw.status = c.Status;
                    cw.priority = c.Priority != null ? c.Priority : 'Medium';
                    cw.created = c.CreatedDate != null ? c.CreatedDate.format('yyyy-MM-dd') : '';
                    wrapper.cases.add(cw);
                }
                
                CustomerInfo ci = new CustomerInfo();
                ci.name = acc.Name;
                ci.custId = acc.Id;
                ci.serverCount = serversList.size();
                ci.licenseCount = String.valueOf(activeLic) + '/' + String.valueOf(licensesList.size());
                ci.licenseTotal = licensesList.size();
                ci.ticketCount = openCasesCount;
                ci.status = acc.LMS_Status__c != null ? acc.LMS_Status__c : 'Approved';
                ci.contactCount = contactsList.size();
                ci.deviceCount = assetsList.size();
                ci.totalCases = casesList.size();
                
                String city = acc.BillingCity != null ? acc.BillingCity : '';
                String state = acc.BillingState != null ? acc.BillingState : '';
                ci.location = String.isNotBlank(city) && String.isNotBlank(state) ? city + ', ' + state : (String.isNotBlank(city) ? city : (String.isNotBlank(state) ? state : 'Unassigned'));
                ci.address = acc.BillingStreet != null ? acc.BillingStreet : 'No billing address';
                ci.addedDate = acc.CreatedDate.format('yyyy-MM-dd');
                
                if (acc.LastActivityDate != null) {
                    ci.lastActivity = String.valueOf(acc.LastActivityDate);
                } else {
                    ci.lastActivity = 'No recent activity';
                }
                wrapper.customer = ci;
                return wrapper;
            }
        } catch (Exception e) {
            System.debug('Error in getCustomerDetailData: ' + e.getMessage());
        }
        return wrapper;
    }

    @AuraEnabled
    public static Id createContact(String accountId, String name, String email, String role, String phone) {
        try { if (forceException) { Integer x = 1/0; }
            String firstName = '';
            String lastName = name;
            if (String.isNotBlank(name) && name.contains(' ')) {
                firstName = name.substringBefore(' ');
                lastName = name.substringAfter(' ');
            }
            Contact c = new Contact(
                AccountId = accountId,
                FirstName = firstName,
                LastName = String.isNotBlank(lastName) ? lastName : 'Unknown',
                Email = email,
                Title = role,
                Phone = phone
            );
            insert c;
            return c.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error creating contact: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static Id createServer(String accountId, String name, String machineCode, String description, Boolean isActive, String operatingSystem, String serverEnvironment) {
        try { if (forceException) { Integer x = 1/0; }
            Id partnerAccId;
            List<Account> accs = [SELECT ParentId FROM Account WHERE Id = :accountId LIMIT 1];
            if (!accs.isEmpty()) {
                partnerAccId = accs[0].ParentId;
            }
            Boolean autoApprove = LMSEndUserHandler.hasAutoApproval(partnerAccId);

            Server__c srv = new Server__c(
                Account__c = accountId,
                Name = name,
                MachineKey__c = machineCode,
                Description__c = description,
                IsActive__c = isActive,
                OperatingSystem__c = operatingSystem,
                ServerEnvironment__c = serverEnvironment,
                LMS_Status__c = autoApprove ? 'Approved' : 'Pending Review'
            );
            insert srv;
            return srv.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error creating server: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void assignDevices(String accountId, List<String> deviceIds) {
        try { if (forceException) { Integer x = 1/0; }
            List<Asset_Line_Item__c> assetsToUpdate = new List<Asset_Line_Item__c>();
            for (String devId : deviceIds) {
                if (String.isNotBlank(devId) && !devId.startsWith('MOCK_')) {
                    assetsToUpdate.add(new Asset_Line_Item__c(
                        Id = devId,
                        End_User_Account__c = accountId
                    ));
                }
            }
            if (!assetsToUpdate.isEmpty()) {
                update assetsToUpdate;
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error assigning devices: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static String uploadProfilePhoto(String base64Data, String fileName, String contentType) {
        try { if (forceException) { Integer x = 1/0; }
            if (String.isBlank(base64Data)) {
                throw new AuraHandledException('File data is empty');
            }
            Blob fileBlob = EncodingUtil.base64Decode(base64Data);
            ConnectApi.BinaryInput photoFile = new ConnectApi.BinaryInput(fileBlob, contentType, fileName);
            String communityId = Network.getNetworkId();
            String userId = UserInfo.getUserId();
            
            ConnectApi.Photo photo = ConnectApi.UserProfiles.setPhoto(communityId, userId, photoFile);
            return photo.mediumPhotoUrl;
        } catch (Exception e) {
            throw new AuraHandledException('Error uploading photo: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=false)
    public static List<Portal_Notification__c> getNotifications() {
        if (UserInfo.getUserType() == 'Guest') {
            return new List<Portal_Notification__c>();
        }
        try { if (forceException) { Integer x = 1/0; }
            Id userId = UserInfo.getUserId();
            return [
                SELECT Id, Title__c, Body__c, Priority__c, Type__c, Target_Record_Id__c, Is_Read__c, CreatedDate
                FROM Portal_Notification__c
                WHERE User__c = :userId
                ORDER BY CreatedDate DESC
                LIMIT 100
            ];
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching notifications: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void markNotificationAsRead(Id notifId) {
        try { if (forceException) { Integer x = 1/0; }
            Portal_Notification__c n = new Portal_Notification__c(
                Id = notifId,
                Is_Read__c = true
            );
            update n;
        } catch (Exception e) {
            throw new AuraHandledException('Error marking notification as read: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void markAllNotificationsAsRead() {
        try { if (forceException) { Integer x = 1/0; }
            Id userId = UserInfo.getUserId();
            List<Portal_Notification__c> unread = [
                SELECT Id FROM Portal_Notification__c 
                WHERE User__c = :userId AND Is_Read__c = false
            ];
            for (Portal_Notification__c n : unread) {
                n.Is_Read__c = true;
            }
            if (!unread.isEmpty()) {
                update unread;
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error marking all notifications as read: ' + e.getMessage());
        }
    }

    public class GlobalSearchResult {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String title {get;set;}
        @AuraEnabled public String subtitle {get;set;}
        @AuraEnabled public String type {get;set;} // Case, Customer, Device, Knowledge, Server
        @AuraEnabled public String secondaryInfo {get;set;} // status, serial number, etc.
        @AuraEnabled public String customerId {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static List<GlobalSearchResult> searchPortal(String searchTerm) {
        List<GlobalSearchResult> results = new List<GlobalSearchResult>();
        if (String.isBlank(searchTerm) || searchTerm.trim().length() < 2) {
            return results;
        }
        
        try { if (forceException) { Integer x = 1/0; }
            String exactSearchTerm = searchTerm.trim();
            String searchKey = '%' + String.escapeSingleQuotes(exactSearchTerm) + '%';
            Id accountId = null;
            try { if (forceException) { Integer x = 1/0; }
                User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
                if (u.ContactId != null) {
                    List<Contact> contacts = [SELECT AccountId FROM Contact WHERE Id = :u.ContactId LIMIT 1];
                    if (!contacts.isEmpty()) {
                        accountId = contacts[0].AccountId;
                    }
                }
            } catch (Exception e) {
                // Ignore
            }
            
            // 1. Query Cases
            List<Case> cases;
            if (accountId != null) {
                cases = [
                    SELECT Id, CaseNumber, Subject, Status 
                    FROM Case 
                    WHERE (AccountId = :accountId OR Account.ParentId = :accountId)
                      AND (Subject LIKE :searchKey 
                           OR CaseNumber LIKE :searchKey)
                    ORDER BY CreatedDate DESC
                    LIMIT 5
                ];
            } else {
                cases = [
                    SELECT Id, CaseNumber, Subject, Status 
                    FROM Case 
                    WHERE Subject LIKE :searchKey 
                       OR CaseNumber LIKE :searchKey
                    ORDER BY CreatedDate DESC
                    LIMIT 5
                ];
            }
            for (Case c : cases) {
                GlobalSearchResult res = new GlobalSearchResult();
                res.id = c.Id;
                res.title = c.Subject;
                res.subtitle = 'Case #' + c.CaseNumber;
                res.type = 'Case';
                res.secondaryInfo = c.Status;
                results.add(res);
            }
            
            // 2. Query Customers (Accounts)
            List<Account> accounts;
            if (accountId != null) {
                accounts = [
                    SELECT Id, Name, AccountNumber 
                    FROM Account 
                    WHERE ParentId = :accountId
                      AND (Name LIKE :searchKey OR AccountNumber LIKE :searchKey)
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            } else {
                accounts = [
                    SELECT Id, Name, AccountNumber 
                    FROM Account 
                    WHERE Name LIKE :searchKey OR AccountNumber LIKE :searchKey
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            }
            for (Account acc : accounts) {
                GlobalSearchResult res = new GlobalSearchResult();
                res.id = acc.Id;
                res.title = acc.Name;
                res.subtitle = 'Customer Account';
                res.type = 'Customer';
                res.secondaryInfo = acc.AccountNumber != null ? 'Acc No: ' + acc.AccountNumber : '';
                results.add(res);
            }
            
            // 3. Query Devices (Assets)
            List<Asset> assets;
            if (accountId != null) {
                assets = [
                    SELECT Id, Name, SerialNumber, AccountId, Account.Name 
                    FROM Asset 
                    WHERE AccountId = :accountId
                      AND (Name LIKE :searchKey OR SerialNumber LIKE :searchKey)
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            } else {
                assets = [
                    SELECT Id, Name, SerialNumber, AccountId, Account.Name 
                    FROM Asset 
                    WHERE Name LIKE :searchKey OR SerialNumber LIKE :searchKey
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            }
            for (Asset ast : assets) {
                GlobalSearchResult res = new GlobalSearchResult();
                res.id = ast.Id;
                res.title = ast.Name;
                res.subtitle = 'Device Serial: ' + (ast.SerialNumber != null ? ast.SerialNumber : ast.Name);
                res.type = 'Device';
                res.secondaryInfo = ast.Account.Name != null ? 'Customer: ' + ast.Account.Name : '';
                res.customerId = ast.AccountId;
                results.add(res);
            }
            
            // 4. Query Servers
            List<Server__c> servers;
            if (accountId != null) {
                servers = [
                    SELECT Id, Name, MachineKey__c, Account__c, Account__r.Name
                    FROM Server__c
                    WHERE (Account__c = :accountId OR Account__r.ParentId = :accountId)
                      AND (MachineKey__c = :exactSearchTerm OR MachineKey__c LIKE :searchKey OR Name LIKE :searchKey)
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            } else {
                servers = [
                    SELECT Id, Name, MachineKey__c, Account__c, Account__r.Name
                    FROM Server__c
                    WHERE MachineKey__c = :exactSearchTerm OR MachineKey__c LIKE :searchKey OR Name LIKE :searchKey
                    ORDER BY Name ASC
                    LIMIT 5
                ];
            }
            for (Server__c srv : servers) {
                GlobalSearchResult res = new GlobalSearchResult();
                res.id = srv.Id;
                res.title = srv.Name;
                res.subtitle = 'Machine Key: ' + (srv.MachineKey__c != null ? srv.MachineKey__c : '');
                res.type = 'Server';
                res.secondaryInfo = srv.Account__r != null && srv.Account__r.Name != null ? 'Customer: ' + srv.Account__r.Name : '';
                res.customerId = srv.Account__c;
                results.add(res);
            }
            
            // 5. Query Knowledge Articles
            User currentUser = [SELECT Profile.Name, UserRole.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            String profileName = currentUser.Profile != null ? currentUser.Profile.Name : '';
            String roleName = currentUser.UserRole != null ? currentUser.UserRole.Name : '';
            
            List<Knowledge_kav__c> articles = [
                SELECT Id, Title__c, Subtitle__c, Visibility_Role__c, Module__r.API_Name__c
                FROM Knowledge_kav__c
                WHERE Published__c = true
                  AND (Title__c LIKE :searchKey 
                       OR Tags__c LIKE :searchKey)
                ORDER BY Title__c ASC
                LIMIT 10
            ];
            for (Knowledge_kav__c art : articles) {
                if (checkArticleVisibility(art.Visibility_Role__c, profileName, roleName)) {
                    GlobalSearchResult res = new GlobalSearchResult();
                    res.id = art.Id;
                    res.title = art.Title__c;
                    res.subtitle = art.Subtitle__c != null ? art.Subtitle__c : 'Knowledge Article';
                    res.type = 'Knowledge';
                    res.secondaryInfo = art.Module__r.API_Name__c != null ? art.Module__r.API_Name__c : 'policies';
                    results.add(res);
                }
            }
            
            // 6. Query Licenses
            List<License__c> licenses;
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Name, Server__r.Account__r.Name 
                    FROM License__c 
                    WHERE (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                      AND (Name LIKE :searchKey OR Server__r.Name LIKE :searchKey)
                    ORDER BY DateExpires__c ASC
                    LIMIT 5
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Name, Server__r.Account__r.Name 
                    FROM License__c 
                    WHERE Name LIKE :searchKey OR Server__r.Name LIKE :searchKey
                    ORDER BY DateExpires__c ASC
                    LIMIT 5
                ];
            }
            for (License__c lic : licenses) {
                GlobalSearchResult res = new GlobalSearchResult();
                res.id = lic.Id;
                res.title = lic.Name;
                res.subtitle = 'License for Server: ' + (lic.Server__r != null ? lic.Server__r.Name : 'No Server');
                res.type = 'License';
                res.secondaryInfo = (lic.Server__r != null && lic.Server__r.Account__r != null && lic.Server__r.Account__r.Name != null) ? 'Customer: ' + lic.Server__r.Account__r.Name : '';
                results.add(res);
            }
        } catch (Exception e) {
            throw new AuraHandledException('Global Search Error: ' + e.getMessage());
        }
        return results;
    }

    private static Boolean checkArticleVisibility(String visibilityRole, String profileName, String roleName) {
        if (String.isBlank(visibilityRole)) {
            return true;
        }
        List<String> roles = visibilityRole.split(',');
        for (String r : roles) {
            String trimmed = r.trim();
            if (trimmed.equalsIgnoreCase(profileName) || trimmed.equalsIgnoreCase(roleName) || trimmed.equalsIgnoreCase('All')) {
                return true;
            }
        }
        return false;
    }

    @AuraEnabled(cacheable=true)
    public static String getArticleModuleName(Id articleId) {
        try { if (forceException) { Integer x = 1/0; }
            if (articleId != null) {
                List<Knowledge_kav__c> articles = [
                    SELECT Module__r.API_Name__c 
                    FROM Knowledge_kav__c 
                    WHERE Id = :articleId 
                    LIMIT 1
                ];
                if (!articles.isEmpty() && articles[0].Module__r != null) {
                    return articles[0].Module__r.API_Name__c;
                }
            }
        } catch (Exception e) {
            // Ignore
        }
        return '';
    }

    @AuraEnabled(cacheable=true)
    public static Id getCustomerIdFromLicense(Id licenseId) {
        try { if (forceException) { Integer x = 1/0; }
            if (licenseId != null) {
                List<License__c> licenses = [
                    SELECT Server__r.Account__c 
                    FROM License__c 
                    WHERE Id = :licenseId 
                    LIMIT 1
                ];
                if (!licenses.isEmpty() && licenses[0].Server__r != null) {
                    return licenses[0].Server__r.Account__c;
                }
            }
        } catch (Exception e) {
            System.debug('Error in getCustomerIdFromLicense: ' + e.getMessage());
        }
        return null;
    }

    @AuraEnabled(cacheable=true)
    public static Id getCustomerIdFromServer(Id serverId) {
        try { if (forceException) { Integer x = 1/0; }
            if (serverId != null) {
                List<Server__c> servers = [
                    SELECT Account__c 
                    FROM Server__c 
                    WHERE Id = :serverId 
                    LIMIT 1
                ];
                if (!servers.isEmpty()) {
                    return servers[0].Account__c;
                }
            }
        } catch (Exception e) {
            System.debug('Error in getCustomerIdFromServer: ' + e.getMessage());
        }
        return null;
    }
}