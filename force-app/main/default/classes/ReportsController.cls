public with sharing class ReportsController {
    
    public class ReportWrapper {
        @AuraEnabled public String id { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String folder { get; set; }
        @AuraEnabled public String createdBy { get; set; }
        @AuraEnabled public String createdOn { get; set; }
        @AuraEnabled public Boolean isCreatedByMe { get; set; }
        @AuraEnabled public Boolean isRecent { get; set; }
        @AuraEnabled public Boolean isPrivate { get; set; }
        @AuraEnabled public Boolean isFavorite { get; set; }
    }

    public class CaseReportWrapper {
        @AuraEnabled public String id { get; set; }
        @AuraEnabled public String caseNumber { get; set; }
        @AuraEnabled public String subject { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String account { get; set; }
        @AuraEnabled public String dateOpened { get; set; }
        @AuraEnabled public String modifiedBy { get; set; }
        @AuraEnabled public Integer age { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public Boolean isOpen { get; set; }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<ReportWrapper> getReports() {
        List<ReportWrapper> wrappers = new List<ReportWrapper>();
        Id currentUserId = UserInfo.getUserId();
        
        try {
            Set<Id> folderIds = new Set<Id>{ '00lAu0000099IIHIA2' };
            for (Folder f : [
                SELECT Id 
                FROM Folder 
                WHERE Type = 'Report'
            ]) {
                folderIds.add(f.Id);
            }
            
            List<Report> reports = [
                SELECT Id, Name, Description, CreatedById, CreatedBy.Name, CreatedDate, OwnerId, Owner.Name 
                FROM Report 
                WHERE OwnerId IN :folderIds
                ORDER BY CreatedDate DESC
                LIMIT 100
            ];
            
            for (Report r : reports) {
                ReportWrapper w = new ReportWrapper();
                w.id = r.Id;
                w.name = r.Name;
                w.description = String.isBlank(r.Description) ? '-' : r.Description;
                w.folder = String.isBlank(r.Owner.Name) ? 'Public Reports' : r.Owner.Name;
                w.createdBy = r.CreatedBy.Name;
                w.createdOn = r.CreatedDate.format('M/d/yyyy, h:mm a');
                w.isCreatedByMe = (r.CreatedById == currentUserId);
                w.isRecent = true; 
                w.isPrivate = false;
                w.isFavorite = false;
                wrappers.add(w);
            }
        } catch (Exception e) {
            System.debug('Error querying Reports: ' + e.getMessage());
        }
        
        return wrappers;
    }
    
    @AuraEnabled(cacheable=true)
    public static String getPartnerAccountId() {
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
            System.debug('Error getting Partner Account ID: ' + e.getMessage());
            return null;
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<CaseReportWrapper> getCaseReportData(String statusFilter, String priorityFilter, String searchFilter) {
        List<CaseReportWrapper> caseList = new List<CaseReportWrapper>();
        
        try {
            User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            Id accountId = null;
            if (u.ContactId != null) {
                List<Contact> contacts = [SELECT AccountId FROM Contact WHERE Id = :u.ContactId LIMIT 1];
                if (!contacts.isEmpty()) {
                    accountId = contacts[0].AccountId;
                }
            }

            List<String> filters = new List<String>();
            if (!String.isBlank(statusFilter) && !statusFilter.contains('All')) {
                filters.add('Status = :statusFilter');
            }
            if (!String.isBlank(priorityFilter)) {
                if(priorityFilter == 'High') {
                    filters.add('Priority IN (\'10\', \'9\', \'8\', \'7\')');
                } else if(priorityFilter == 'Medium') {
                    filters.add('Priority IN (\'6\', \'5\', \'4\')');     
                } else if(priorityFilter == 'Low') {
                    filters.add('Priority IN (\'3\', \'2\', \'1\')');
                }
            }
            if (!String.isBlank(searchFilter)) {
                filters.add('(Account.Name LIKE :(\'%' + searchFilter + '%\') OR Subject LIKE :(\'%' + searchFilter + '%\') OR Description LIKE :(\'%' + searchFilter + '%\'))');
            }
            
            Id userId = UserInfo.getUserId();
            List<Case> cases;
            String query = 'SELECT Id, CaseNumber, Subject, Status, Account.Name, CreatedDate, LastModifiedBy.Name, Type, Description, IsClosed FROM Case WHERE ';
            if (accountId != null) {
                query += ' (AccountId = :accountId OR CreatedById = :userId) ';
                if(filters.size() > 0) {
                    query += ' AND ' + String.join(filters, ' AND ');
                }
                query += ' ORDER BY Status ASC, CreatedDate DESC LIMIT 200';
                cases = database.query(query);
            } else {
                query += ' CreatedById = :userId ';
                if(filters.size() > 0) {
                    query += ' AND ' + String.join(filters, ' AND ');
                }
                query += ' ORDER BY Status ASC, CreatedDate DESC LIMIT 200';
                cases = database.query(query);
            }
            
            for (Case c : cases) {
                CaseReportWrapper w = new CaseReportWrapper();
                w.id = c.Id;
                w.caseNumber = c.CaseNumber;
                w.subject = String.isBlank(c.Subject) ? '-' : c.Subject;
                w.status = c.Status;
                w.account = (c.Account != null) ? c.Account.Name : '-';
                w.dateOpened = c.CreatedDate.format('M/d/yyyy, h:mm a');
                w.modifiedBy = c.LastModifiedBy.Name;
                
                // Calculate age in days
                Integer daysAge = Date.valueOf(c.CreatedDate).daysBetween(Date.today());
                w.age = daysAge;
                
                w.type = String.isBlank(c.Type) ? '-' : c.Type;
                w.description = String.isBlank(c.Description) ? '-' : c.Description;
                w.isOpen = !c.IsClosed;
                caseList.add(w);
            }
        } catch (Exception e) {
            System.debug('Error querying Cases: ' + e.getMessage());
        }
        
        return caseList;
    }

    @AuraEnabled(cacheable=true)
    public static List<PartnerPortalDeviceController.AssetWrapper> getDeviceReportData(String searchFilter) {
        List<PartnerPortalDeviceController.AssetWrapper> wrappers = new List<PartnerPortalDeviceController.AssetWrapper>();
        try {
            User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            Id accountId = null;
            if (u.ContactId != null) {
                List<Contact> contacts = [SELECT AccountId FROM Contact WHERE Id = :u.ContactId LIMIT 1];
                if (!contacts.isEmpty()) {
                    accountId = contacts[0].AccountId;
                }
            }
            
            List<Asset> assets = new QueryHelper().queryAssets(accountId, searchFilter);
            
            for (Asset a : assets) {
                wrappers.add(new PartnerPortalDeviceController.AssetWrapper(a));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return wrappers;
    }

    @AuraEnabled(cacheable=true)
    public static List<PartnerPortalLicenseController.DetailedRenewalWrapper> getLicenseReportData(String searchFilter) {
        List<PartnerPortalLicenseController.DetailedRenewalWrapper> wrappers = new List<PartnerPortalLicenseController.DetailedRenewalWrapper>();
        try {
            User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            Id accountId = null;
            if (u.ContactId != null) {
                List<Contact> contacts = [SELECT AccountId FROM Contact WHERE Id = :u.ContactId LIMIT 1];
                if (!contacts.isEmpty()) {
                    accountId = contacts[0].AccountId;
                }
            }
            
            if (accountId == null) {
                return wrappers;
            }
            
            List<License__c> licenses = new QueryHelper().queryLicenses(accountId, searchFilter);
            
            Set<Id> accountIds = new Set<Id>();
            for (License__c lic : licenses) {
                if (lic.Server__r.Account__c != null) {
                    accountIds.add(lic.Server__r.Account__c);
                }
            }
            
            Map<Id, String> accountToContactMap = new Map<Id, String>();
            if (!accountIds.isEmpty()) {
                List<Contact> contacts = [SELECT Id, Name, AccountId FROM Contact WHERE AccountId IN :accountIds];
                for (Contact c : contacts) {
                    if (!accountToContactMap.containsKey(c.AccountId)) {
                        accountToContactMap.put(c.AccountId, c.Name);
                    }
                }
            }
            
            for (License__c lic : licenses) {
                String contactName = accountToContactMap.get(lic.Server__r.Account__c);
                wrappers.add(new PartnerPortalLicenseController.DetailedRenewalWrapper(lic, contactName, null, false));
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return wrappers;
    }
    


    @TestVisible
    private static List<CaseReportWrapper> getMockCases() {
        List<CaseReportWrapper> mocks = new List<CaseReportWrapper>();

        // --- Group New (6 items) ---
        mocks.add(createMockCase('c-1', '00001001', '-', 'New', 'Cosmos Ltd', '2/16/2026, 9:33 PM', 'A & Z Enterprise', 1927, 'Mechanical', true));
        mocks.add(createMockCase('c-2', '00001002', 'Solar Panel Warranty', 'New', 'Cosmos Ltd', '2/16/2026, 9:39 PM', 'A & Z Enterprise', 1927, 'Structural', true));
        mocks.add(createMockCase('c-3', '00001003', '-', 'New', 'Cosmos Ltd', '2/17/2026, 9:43 PM', 'A & Z Enterprise', 1903, 'Structural', true));
        mocks.add(createMockCase('c-4', '00001004', '-', 'New', 'Cosmos Ltd', '2/17/2026, 9:31 PM', 'A & Z Enterprise', 1903, 'Electronic', true));
        mocks.add(createMockCase('c-5', '00001005', '-', 'New', 'FDC Inc', '2/17/2026, 3:08 AM', 'A & Z Enterprise', 1922, 'Electronic', true));
        mocks.add(createMockCase('c-6', '00001006', 'Feature enhancement request: biometric logs', 'New', 'A & Z Enterprise', '2/11/2026, 2:30 AM', 'A & Z Enterprise', 2066, 'Electronic', true));

        // --- Group Working (4 items) ---
        mocks.add(createMockCase('c-7', '00001007', 'My Device is not Working', 'Working', 'Test_ABC_INC', '2/11/2026, 3:12 AM', 'User1770705652327505272', 2066, '-', true));
        mocks.add(createMockCase('c-8', '00001008', 'My Device is not Working', 'Working', 'FDC Inc', '2/11/2026, 2:46 AM', 'User1770705652327505272', 2066, '-', true));
        mocks.add(createMockCase('c-9', '00001009', 'Device is not working', 'Working', 'A & Z Enterprise', '2/13/2026, 2:01 AM', 'User1770705652327505272', 2019, '-', true));
        mocks.add(createMockCase('c-10', '00001010', 'Access Control API not responding', 'Working', 'A & Z Enterprise', '2/11/2026, 2:28 AM', 'A & Z Enterprise', 2066, 'Electrical', true));

        // --- Group Escalated (2 items) ---
        mocks.add(createMockCase('c-11', '00001011', 'Severe network disconnect on IXM device', 'Escalated', 'Cosmos Ltd', '2/15/2026, 8:40 AM', 'A & Z Enterprise', 1910, 'Structural', true));
        mocks.add(createMockCase('c-12', '00001012', 'High temperature warning alerts', 'Escalated', 'FDC Inc', '2/16/2026, 1:15 PM', 'A & Z Enterprise', 1905, 'Mechanical', true));

        return mocks;
    }

    private static CaseReportWrapper createMockCase(String id, String num, String subject, String status, String acc, String dt, String modBy, Integer age, String type, Boolean isOpen) {
        CaseReportWrapper w = new CaseReportWrapper();
        w.id = id;
        w.caseNumber = num;
        w.subject = subject;
        w.status = status;
        w.account = acc;
        w.dateOpened = dt;
        w.modifiedBy = modBy;
        w.age = age;
        w.type = type;
        w.description = '-';
        w.isOpen = isOpen;
        return w;
    }

    private without sharing class QueryHelper {
        public List<Asset> queryAssets(Id accountId, String searchFilter) {
            String likeFilter = '%' + searchFilter + '%';
            String queryStr = 'SELECT Id, Name, SerialNumber, Account.Name, InstallDate, PurchaseDate FROM Asset';
            List<String> conditions = new List<String>();
            if (accountId != null) {
                conditions.add('AccountId = :accountId');
            }
            if (!String.isBlank(searchFilter)) {
                conditions.add('(Name LIKE :likeFilter OR SerialNumber LIKE :likeFilter OR Account.Name LIKE :likeFilter)');
            }
            if (!conditions.isEmpty()) {
                queryStr += ' WHERE ' + String.join(conditions, ' AND ');
            }
            queryStr += ' ORDER BY Name ASC LIMIT 100';
            return Database.query(queryStr);
        }

        public List<License__c> queryLicenses(Id accountId, String searchFilter) {
            String likeFilter = '%' + searchFilter + '%';
            String queryStr = 'SELECT Id, Name, DateExpires__c, Is_Featured__c, Server__r.Name, Server__r.Account__c, Server__r.Account__r.Name, ' +
                'Renewal_Opportunity_Window__c, LicenseTypeName__c, ModuleName__c, LicenseKey__c, (SELECT Id, FeatureName__c FROM License_Features__r) ' +
                'FROM License__c ' +
                'WHERE DateExpires__c != null ' +
                'AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId) ';
            if (!String.isBlank(searchFilter)) {
                queryStr += 'AND (Name LIKE :likeFilter OR Server__r.Name LIKE :likeFilter OR Server__r.Account__r.Name LIKE :likeFilter OR LicenseTypeName__c LIKE :likeFilter OR ModuleName__c LIKE :likeFilter) ';
            }
            queryStr += 'ORDER BY DateExpires__c ASC LIMIT 100';
            return Database.query(queryStr);
        }
    }

}