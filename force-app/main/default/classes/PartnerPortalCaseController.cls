public without sharing class PartnerPortalCaseController {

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
        @AuraEnabled public String lastModifiedDate {get;set;}
        
        public CaseWrapper() {}
        public CaseWrapper(Case c) {
            this.id = c.Id;
            this.caseNumber = c.CaseNumber;
            // Range-based priority mapping: 1–3=Low, 4–6=Medium, 7–10=High
            if (String.isNotBlank(c.Priority)) {
                try {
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
            this.lastModifiedDate = c.LastModifiedDate != null ? c.LastModifiedDate.format('yyyy-MM-dd\'T\'HH:mm:ss.SSSZ') : '';
            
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

    public class FileWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String title {get;set;}
        @AuraEnabled public String extension {get;set;}
        @AuraEnabled public String size {get;set;}
        @AuraEnabled public String createdDate {get;set;}
        @AuraEnabled public String downloadUrl {get;set;}
    }

    public class FileUploadWrapper {
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String base64Data {get;set;}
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
        @AuraEnabled public String description_c {get;set;}
        @AuraEnabled public String lastModifiedDate {get;set;}
        @AuraEnabled public String assetId {get;set;}
        @AuraEnabled public String assetName {get;set;}
        @AuraEnabled public String assetSerialNumber {get;set;}
        @AuraEnabled public String assetStatus {get;set;}
        @AuraEnabled public List<FileWrapper> attachments {get;set;}
        @AuraEnabled public String createdDate {get;set;}
        
        public CaseDetailWrapper() {}
        public CaseDetailWrapper(Case c) {
            this.id = c.Id;
            this.caseNumber = c.CaseNumber;
            this.status = c.Status != null ? c.Status : '';
            this.customerAccount = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            // Range-based priority mapping: 1–3=Low, 4–6=Medium, 7–10=High
            if (String.isNotBlank(c.Priority)) {
                try {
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
            this.description_c = c.description__c != null ? c.description__c : '';
            this.lastModifiedDate = c.LastModifiedDate != null ? c.LastModifiedDate.format('yyyy-MM-dd\'T\'HH:mm:ss.SSSZ') : '';
            this.assetId = c.AssetId;
            this.assetName = c.Asset != null && c.Asset.Name != null ? c.Asset.Name : '';
            this.assetSerialNumber = c.Asset != null && c.Asset.SerialNumber != null ? c.Asset.SerialNumber : '';
            this.assetStatus = c.Asset != null && c.Asset.Status != null ? c.Asset.Status : '';
            this.createdDate = c.CreatedDate != null ? c.CreatedDate.format('yyyy-MM-dd') : '';
            this.attachments = new List<FileWrapper>();
            for (ContentDocumentLink cdl : [
                SELECT ContentDocumentId, ContentDocument.Title, ContentDocument.FileExtension, ContentDocument.ContentSize, ContentDocument.CreatedDate 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :c.Id
            ]) {
                FileWrapper fw = new FileWrapper();
                fw.id = cdl.ContentDocumentId;
                fw.title = cdl.ContentDocument.Title;
                fw.extension = cdl.ContentDocument.FileExtension;
                fw.size = formatFileSize(cdl.ContentDocument.ContentSize);
                fw.createdDate = cdl.ContentDocument.CreatedDate.format('M/d/yyyy, h:mm a');
                fw.downloadUrl = '/sfc/servlet.shepherd/document/download/' + cdl.ContentDocumentId;
                this.attachments.add(fw);
            }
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
        @AuraEnabled public String sortDate {get;set;}
        @AuraEnabled public String text {get;set;}
        @AuraEnabled public String description {get;set;}
        @AuraEnabled public Integer likesCount {get;set;}
        @AuraEnabled public Boolean isLiked {get;set;}
        @AuraEnabled public List<FeedCommentWrapper> comments {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public String toAddress {get;set;}
        
        public FeedItemWrapper() {
            this.comments = new List<FeedCommentWrapper>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static Integer getOpenCasesCount() {
        if (UserInfo.getUserType() == 'Guest') {
            return 0;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            Id userId = UserInfo.getUserId();
            Integer count = 0;
            Integer totalCases = 0;
            if (accountId != null) {
                totalCases = [SELECT Count() FROM Case WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                if (totalCases > 0) {
                    count = [SELECT Count() FROM Case WHERE Status = 'Open' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                    return count;
                }
            } else {
                totalCases = [SELECT Count() FROM Case WHERE CreatedById = :userId];
                if (totalCases > 0) {
                    count = [SELECT Count() FROM Case WHERE Status = 'Open' AND CreatedById = :userId];
                    return count;
                }
            }
            return 0;
        } catch (Exception e) {
            System.debug('Error in getOpenCasesCount: ' + e.getMessage());
            return 0;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<CaseWrapper> getPortalCases() {
        List<CaseWrapper> results = new List<CaseWrapper>();
        if (UserInfo.getUserType() == 'Guest') {
            return results;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            Id userId = UserInfo.getUserId();
            List<Case> cases;
            if (accountId != null) {
                cases = [
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, ClosedDate, Description, description__c, IsClosed, LastModifiedDate
                    FROM Case
                    WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId
                    ORDER BY CreatedDate DESC
                    LIMIT 100
                ];
            } else {
                cases = [
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, ClosedDate, Description, description__c, IsClosed, LastModifiedDate
                    FROM Case
                    WHERE CreatedById = :userId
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
        if (UserInfo.getUserType() == 'Guest') {
            return stats;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            Id userId = UserInfo.getUserId();
            
            Integer totalCases = 0;
            Integer newCases = 0;
            Integer openCases = 0;
            Integer pendingCases = 0;
            Integer resolvedCases = 0;
            Integer closedCases = 0;
            Integer openRmaCount = 0;
            
            Set<String> openRmaStatuses = new Set<String>{
                'Initiated',
                'Device Received',
                'Under Reapir',
                'Under Repair',
                'Under Repaired',
                'Under Burning',
                'Replacement',
                'RMA On Hold'
            };

            if (accountId != null) {
                totalCases = [SELECT Count() FROM Case WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                newCases = [SELECT Count() FROM Case WHERE Status = 'New' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                openCases = [SELECT Count() FROM Case WHERE Status NOT IN ('New', 'Pending', 'Resolved', 'Closed') AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                pendingCases = [SELECT Count() FROM Case WHERE Status = 'Pending' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                resolvedCases = [SELECT Count() FROM Case WHERE Status = 'Resolved' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                closedCases = [SELECT Count() FROM Case WHERE Status = 'Closed' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                openRmaCount = [SELECT Count() FROM Case WHERE IsClosed = false AND CreatedById = :userId AND (AccountId = :accountId OR Account.ParentId = :accountId)
                    AND (RMA_Number__c != null OR custom_rma_number__c != null)
                    AND (RMA_Status__c IN :openRmaStatuses OR custom_rma_status__c IN :openRmaStatuses)];
            } else {
                totalCases = [SELECT Count() FROM Case WHERE CreatedById = :userId];
                newCases = [SELECT Count() FROM Case WHERE Status = 'New' AND CreatedById = :userId];
                openCases = [SELECT Count() FROM Case WHERE Status NOT IN ('New', 'Pending', 'Resolved', 'Closed') AND CreatedById = :userId];
                pendingCases = [SELECT Count() FROM Case WHERE Status = 'Pending' AND CreatedById = :userId];
                resolvedCases = [SELECT Count() FROM Case WHERE Status = 'Resolved' AND CreatedById = :userId];
                closedCases = [SELECT Count() FROM Case WHERE Status = 'Closed' AND CreatedById = :userId];
                openRmaCount = [SELECT Count() FROM Case WHERE IsClosed = false AND CreatedById = :userId
                    AND (RMA_Number__c != null OR custom_rma_number__c != null)
                    AND (RMA_Status__c IN :openRmaStatuses OR custom_rma_status__c IN :openRmaStatuses)];
            }
            
            stats.add(new StatWrapper('Total Cases', String.valueOf(totalCases), 'standard:case', 'icon-box icon-box-grey'));
            stats.add(new StatWrapper('New', String.valueOf(newCases), 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Open', String.valueOf(openCases), 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Pending', String.valueOf(pendingCases), 'standard:clock', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Resolved', String.valueOf(resolvedCases), 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Close', String.valueOf(closedCases), 'standard:close', 'icon-box icon-box-red'));
            stats.add(new StatWrapper('Open RMA', String.valueOf(openRmaCount), 'standard:task2', 'icon-box icon-box-purple'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            stats.add(new StatWrapper('Total Cases', '0', 'standard:case', 'icon-box icon-box-grey'));
            stats.add(new StatWrapper('New', '0', 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Open', '0', 'standard:announcement', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Pending', '0', 'standard:clock', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Resolved', '0', 'standard:task2', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Close', '0', 'standard:close', 'icon-box icon-box-red'));
            stats.add(new StatWrapper('Open RMA', '0', 'standard:task2', 'icon-box icon-box-purple'));
        }
        return stats;
    }

    @AuraEnabled(cacheable=true)
    public static List<DropdownOption> getCaseCustomerOptions() {
        List<DropdownOption> options = new List<DropdownOption>();
        try {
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
        try {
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
        try {
            String resolvedType = 'Question';
            if (String.isNotBlank(category)) {
                if (category == 'Technical Issue' || category == 'Technical' || category == 'Hardware' || category.equalsIgnoreCase('Problem')) {
                    resolvedType = 'Problem';
                } else if (category.equalsIgnoreCase('Feature Request')) {
                    resolvedType = 'Feature Request';
                } else if (category.equalsIgnoreCase('License Related')) {
                    resolvedType = 'Question';
                } else if (category.equalsIgnoreCase('Billing')) {
                    resolvedType = 'Billing';
                } else {
                    resolvedType = category;
                }
            }
            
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

            Id myContactId = null;
            try {
                User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
                myContactId = u.ContactId;
            } catch (Exception e) {
                // Ignore
            }

            Group defaultQueue = null;
            try {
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
            
            if (myContactId != null) {
                newCase.ContactId = myContactId;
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
            
            if (String.isNotBlank(deviceSerial)) {
                List<Asset> assets = [SELECT Id FROM Asset WHERE SerialNumber = :deviceSerial OR Name = :deviceSerial LIMIT 1];
                if (!assets.isEmpty()) {
                    newCase.AssetId = assets[0].Id;
                }
            }

            if (String.isNotBlank(serverId)) {
                newCase.Server__c = serverId;
            }
            
            insert newCase;
            return newCase.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error creating case: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static CaseDetailWrapper getCaseDetails(String caseId) {
        try {
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                List<Case> cases = [
                    SELECT Id, CaseNumber, Status, Account.Name, Priority, Type, Reason, Origin, 
                           Contact.Name, Contact.Phone, Contact.Email, SuppliedEmail, SuppliedName, 
                           SuppliedCompany, SuppliedPhone, CreatedDate, ClosedDate, Subject, Description, description__c,
                           LastModifiedBy.Name, LastModifiedDate,
                           AssetId, Asset.Name, Asset.SerialNumber, Asset.Status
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
        try {
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                Case cRecord;
                List<Case> caseList = [SELECT Id, Subject, Priority, Status, CaseNumber FROM Case WHERE Id = :caseId LIMIT 1];
                if (!caseList.isEmpty()) {
                    cRecord = caseList[0];
                }

                // Collect User IDs to fetch their Contact names in a bulkified query later
                Set<Id> userIds = new Set<Id>();

                // 1. Fetch FeedItems
                List<FeedItem> items = [
                    SELECT Id, CreatedById, CreatedDate, Body, Title, Type, LikeCount
                    FROM FeedItem
                    WHERE ParentId = :caseId
                    ORDER BY CreatedDate DESC
                    LIMIT 50
                ];
                
                Set<Id> itemIds = new Set<Id>();
                for (FeedItem fi : items) {
                    itemIds.add(fi.Id);
                    userIds.add(fi.CreatedById);
                }
                
                Map<Id, List<FeedCommentWrapper>> commentMap = new Map<Id, List<FeedCommentWrapper>>();
                List<FeedComment> comments = new List<FeedComment>();
                if (!itemIds.isEmpty()) {
                    comments = [
                        SELECT Id, FeedItemId, CreatedById, CreatedDate, CommentBody
                        FROM FeedComment
                        WHERE FeedItemId IN :itemIds
                        ORDER BY CreatedDate ASC
                    ];
                    for (FeedComment fc : comments) {
                        userIds.add(fc.CreatedById);
                    }
                }

                // 2. Fetch CaseHistory
                List<CaseHistory> historyItems = [
                    SELECT Id, CreatedById, CreatedDate, Field, OldValue, NewValue
                    FROM CaseHistory
                    WHERE CaseId = :caseId
                    ORDER BY CreatedDate DESC
                    LIMIT 50
                ];
                for (CaseHistory ch : historyItems) {
                    userIds.add(ch.CreatedById);
                }

                // 3. Fetch CaseComments
                List<CaseComment> caseComments = [
                    SELECT Id, CommentBody, CreatedById, CreatedDate
                    FROM CaseComment
                    WHERE ParentId = :caseId
                    ORDER BY CreatedDate DESC
                    LIMIT 50
                ];
                for (CaseComment cc : caseComments) {
                    userIds.add(cc.CreatedById);
                }

                // Bulk query Users and their Contact Names
                Map<Id, User> usersMap = new Map<Id, User>();
                if (!userIds.isEmpty()) {
                    usersMap = new Map<Id, User>([
                        SELECT Id, Name, Contact.Name 
                        FROM User 
                        WHERE Id IN :userIds
                    ]);
                }

                // Map FeedComments to their respective wrapper
                if (!comments.isEmpty()) {
                    for (FeedComment fc : comments) {
                        if (!commentMap.containsKey(fc.FeedItemId)) {
                            commentMap.put(fc.FeedItemId, new List<FeedCommentWrapper>());
                        }
                        User usr = usersMap.get(fc.CreatedById);
                        String fcAuthorName = (usr != null && usr.Contact != null && String.isNotBlank(usr.Contact.Name)) ? usr.Contact.Name : (usr != null ? usr.Name : 'System');
                        commentMap.get(fc.FeedItemId).add(new FeedCommentWrapper(
                            fc.Id,
                            fcAuthorName,
                            fc.CreatedDate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\''),
                            fc.CommentBody
                        ));
                    }
                }

                for (FeedItem fi : items) {
                    FeedItemWrapper w = new FeedItemWrapper();
                    w.id = fi.Id;
                    User usr = usersMap.get(fi.CreatedById);
                    w.author = (usr != null && usr.Contact != null && String.isNotBlank(usr.Contact.Name)) ? usr.Contact.Name : (usr != null ? usr.Name : 'System');
                    w.createdDate = fi.CreatedDate.format('M/d/yyyy, h:mm a');
                    w.sortDate = fi.CreatedDate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
                    String feedText = '';
                    if (fi.Type == 'CreateRecordEvent' && cRecord != null) {
                        String priorityVal = cRecord.Priority;
                        if (priorityVal == '10') {
                            priorityVal = 'High';
                        } else if (priorityVal == '6') {
                            priorityVal = 'Medium';
                        } else if (priorityVal == '3') {
                            priorityVal = 'Low';
                        }
                        feedText = 'Subject: ' + (cRecord.Subject != null ? cRecord.Subject : '') + '\n' +
                                   'Priority: ' + (priorityVal != null ? priorityVal : '') + '\n' +
                                   'Status: ' + (cRecord.Status != null ? cRecord.Status : '') + '\n' +
                                   'Case Number: ' + (cRecord.CaseNumber != null ? cRecord.CaseNumber : '');
                    } else {
                        if (fi.Title != null && fi.Title.trim().length() > 0) {
                            feedText += fi.Title;
                        }
                        if (fi.Body != null && fi.Body.trim().length() > 0) {
                            if (feedText != '') {
                                    feedText += '\n\n';
                            }
                            feedText += fi.Body.replaceAll('<[^>]*>', '');
                        }
                    }
                    w.text = feedText;
                    w.description = feedText;
                    w.likesCount = fi.LikeCount != null ? fi.LikeCount : 0;
                    w.isLiked = false;
                    w.type = 'Post';
                    if (commentMap.containsKey(fi.Id)) {
                        w.comments = commentMap.get(fi.Id);
                    }
                    feeds.add(w);
                }

                for (CaseHistory ch : historyItems) {
                    FeedItemWrapper w = new FeedItemWrapper();
                    w.id = ch.Id;
                    User usr = usersMap.get(ch.CreatedById);
                    w.author = (usr != null && usr.Contact != null && String.isNotBlank(usr.Contact.Name)) ? usr.Contact.Name : (usr != null ? usr.Name : 'System');
                    w.createdDate = ch.CreatedDate.format('M/d/yyyy, h:mm a');
                    w.sortDate = ch.CreatedDate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
                    String historyText = '';
                    if (ch.Field != null) {
                        String fieldName = ch.Field;
                        if (fieldName.equalsIgnoreCase('created')) {
                            historyText = 'Case created.';
                        } else {
                            String oldVal = (ch.OldValue != null) ? String.valueOf(ch.OldValue) : null;
                            String newVal = (ch.NewValue != null) ? String.valueOf(ch.NewValue) : null;
                            
                            // Map Priority values
                            if (fieldName.equalsIgnoreCase('priority')) {
                                if (oldVal == '10') oldVal = 'High';
                                else if (oldVal == '6') oldVal = 'Medium';
                                else if (oldVal == '3') oldVal = 'Low';
                                
                                if (newVal == '10') newVal = 'High';
                                else if (newVal == '6') newVal = 'Medium';
                                else if (newVal == '3') newVal = 'Low';
                            }
                            
                            String fieldLabel = fieldName;
                            if (fieldLabel.equalsIgnoreCase('priority')) {
                                fieldLabel = 'Priority';
                            } else if (fieldLabel.equalsIgnoreCase('status')) {
                                fieldLabel = 'Status';
                            } else if (fieldLabel.equalsIgnoreCase('owner')) {
                                fieldLabel = 'Owner';
                            } else if (fieldLabel.equalsIgnoreCase('subject')) {
                                fieldLabel = 'Subject';
                            } else if (fieldLabel.equalsIgnoreCase('description')) {
                                fieldLabel = 'Description';
                            } else if (fieldLabel.length() > 0) {
                                fieldLabel = fieldLabel.substring(0, 1).toUpperCase() + fieldLabel.substring(1);
                            }
                            
                            if (oldVal != null && newVal != null) {
                                historyText = fieldLabel + ' changed to ' + newVal + ' from ' + oldVal + '.';
                            } else if (newVal != null) {
                                historyText = fieldLabel + ' set to ' + newVal + '.';
                            } else if (oldVal != null) {
                                historyText = fieldLabel + ' was ' + oldVal + '.';
                            }
                        }
                    }
                    w.text = historyText;
                    w.description = historyText;
                    w.likesCount = 0;
                    w.isLiked = false;
                    w.type = 'History';
                    feeds.add(w);
                }

                // 3. Fetch EmailMessages
                List<EmailMessage> emails = [
                    SELECT Id, Subject, TextBody, HtmlBody, FromName, FromAddress, ToAddress, CreatedDate
                    FROM EmailMessage
                    WHERE ParentId = :caseId
                    ORDER BY CreatedDate DESC
                    LIMIT 50
                ];
                for (EmailMessage em : emails) {
                    FeedItemWrapper w = new FeedItemWrapper();
                    w.id = em.Id;
                    w.author = String.isNotBlank(em.FromName) ? em.FromName : em.FromAddress;
                    w.createdDate = em.CreatedDate.format('M/d/yyyy, h:mm a');
                    w.sortDate = em.CreatedDate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
                    
                    String subject = em.Subject != null ? em.Subject : '';
                    subject = subject.replaceAll('(?i)\\[\\s*thread::[a-zA-Z0-9]+::\\s*\\]', '');
                    subject = subject.replaceAll('(?i)thread::[a-zA-Z0-9]+::', '');
                    subject = subject.trim();
                    
                    String body = '';
                    if (String.isNotBlank(em.TextBody)) {
                        body = em.TextBody;
                    } else if (String.isNotBlank(em.HtmlBody)) {
                        body = em.HtmlBody.replaceAll('<[^>]*>', '');
                    }
                    body = body.replaceAll('(?i)\\[\\s*thread::[a-zA-Z0-9]+::\\s*\\]', '');
                    body = body.replaceAll('(?i)thread::[a-zA-Z0-9]+::', '');
                    body = body.trim();
                    
                    String emailText = 'Subject: ' + subject;
                    if (String.isNotBlank(body)) {
                        emailText += '\n\n' + body;
                    }
                    w.text = emailText;
                    w.description = emailText;
                    w.likesCount = 0;
                    w.isLiked = false;
                    w.type = 'Email';
                    w.toAddress = String.isNotBlank(em.ToAddress) ? em.ToAddress : '';
                    feeds.add(w);
                }

                for (CaseComment cc : caseComments) {
                    FeedItemWrapper w = new FeedItemWrapper();
                    w.id = cc.Id;
                    User usr = usersMap.get(cc.CreatedById);
                    w.author = (usr != null && usr.Contact != null && String.isNotBlank(usr.Contact.Name)) ? usr.Contact.Name : (usr != null ? usr.Name : 'System');
                    w.createdDate = cc.CreatedDate.format('M/d/yyyy, h:mm a');
                    w.sortDate = cc.CreatedDate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
                    w.text = cc.CommentBody;
                    w.description = cc.CommentBody;
                    w.likesCount = 0;
                    w.isLiked = false;
                    w.type = 'Comment';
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
        try {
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
                w.sortDate = DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
                w.text = text;
                w.description = text;
                w.likesCount = 0;
                w.isLiked = false;
                w.type = 'Post';
                return w;
            }
        } catch (Exception e) {
            System.debug('Error in postCaseFeed: ' + e.getMessage());
        }

        FeedItemWrapper w = new FeedItemWrapper();
        w.id = 'MOCK_FEED_' + DateTime.now().getTime();
        w.author = 'You (Portal Partner)';
        w.createdDate = DateTime.now().format('M/d/yyyy, h:mm a');
        w.sortDate = DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
        w.text = text;
        w.description = text;
        w.likesCount = 0;
        w.isLiked = false;
        w.type = 'Post';
        return w;
    }

    @AuraEnabled
    public static FeedCommentWrapper postCaseComment(String feedItemId, String text) {
        try {
            if (String.isNotBlank(feedItemId) && !feedItemId.startsWith('MOCK_')) {
                FeedComment fc = new FeedComment(
                    FeedItemId = feedItemId,
                    CommentBody = text
                );
                insert fc;
                
                return new FeedCommentWrapper(
                    fc.Id,
                    UserInfo.getName(),
                    DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\''),
                    text
                );
            }
        } catch (Exception e) {
            System.debug('Error in postCaseComment: ' + e.getMessage());
        }

        return new FeedCommentWrapper(
            'MOCK_COMMENT_' + DateTime.now().getTime(),
            'You (Portal Partner)',
            DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\''),
            text
        );
    }

    @AuraEnabled
    public static void closePortalCase(String caseId, String reason, String comment) {
        try {
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                Case c = [SELECT Id, ContactId, Cause_Code__c, Defect_Code__c, Reason, AccountId, CreatedById FROM Case WHERE Id = :caseId LIMIT 1];
                c.Status = 'Closed';
                
                if (String.isNotBlank(reason)) {
                    c.Reason = reason;
                    c.Close_Reason__c = reason;
                }
                if (String.isNotBlank(comment)) {
                    c.Close_Comment__c = comment;
                }
                
                if (c.ContactId == null) {
                    User creator = [SELECT ContactId FROM User WHERE Id = :c.CreatedById LIMIT 1];
                    if (creator.ContactId != null) {
                        c.ContactId = creator.ContactId;
                    } else {
                        User currentUser = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
                        if (currentUser.ContactId != null) {
                            c.ContactId = currentUser.ContactId;
                        }
                    }
                }
                
                if (String.isBlank(c.Cause_Code__c)) {
                    c.Cause_Code__c = 'Closed by partner via Portal.';
                }
                
                if (String.isBlank(c.Defect_Code__c)) {
                    c.Defect_Code__c = 'Other';
                }
                
                update c;
                
                if (String.isNotBlank(comment)) {
                    FeedItem fi = new FeedItem(
                        ParentId = caseId,
                        Body = comment
                    );
                    insert fi;
                }
            }
        } catch (Exception e) {
            if (Test.isRunningTest()) {
                throw e;
            }
            throw new AuraHandledException('Error closing case: ' + e.getMessage());
        }
    }

    public class FeedbackWrapper {
        @AuraEnabled public Decimal technical {get;set;}
        @AuraEnabled public Decimal communication {get;set;}
        @AuraEnabled public Decimal speed {get;set;}
        @AuraEnabled public Decimal overall {get;set;}
        @AuraEnabled public String comments {get;set;}
        @AuraEnabled public Boolean exists {get;set;}
        @AuraEnabled public String agentName {get;set;}
    }

    @AuraEnabled
    public static Id saveFeedback(
        String caseNumber, 
        Decimal technical, 
        Decimal communication, 
        Decimal speed, 
        Decimal overall, 
        String comments
    ) {
        try {
            Id caseId = null;
            if (String.isNotBlank(caseNumber) && !caseNumber.startsWith('MOCK_')) {
                List<Case> cases = [SELECT Id FROM Case WHERE CaseNumber = :caseNumber LIMIT 1];
                if (!cases.isEmpty()) {
                    caseId = cases[0].Id;
                }
            }
            
            Case_Feedback__c fb = new Case_Feedback__c(
                Case__c = caseId,
                Technical_Rating__c = technical,
                Communication_Rating__c = communication,
                Speed_Rating__c = speed,
                Overall_Rating__c = overall,
                Comments__c = comments
            );
            insert fb;
            return fb.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Error saving feedback: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static FeedbackWrapper getFeedback(String caseNumber) {
        FeedbackWrapper wrapper = new FeedbackWrapper();
        wrapper.exists = false;
        try {
            if (String.isNotBlank(caseNumber) && !caseNumber.startsWith('MOCK_')) {
                List<Case> cases = [SELECT Owner.Name, Owner.Type, LastModifiedBy.Name FROM Case WHERE CaseNumber = :caseNumber LIMIT 1];
                if (!cases.isEmpty()) {
                    if (cases[0].Owner.Type == 'User') {
                        wrapper.agentName = cases[0].Owner.Name;
                    } else {
                        wrapper.agentName = cases[0].LastModifiedBy.Name;
                    }
                }

                List<Case_Feedback__c> feedbacks = [
                    SELECT Technical_Rating__c, Communication_Rating__c, Speed_Rating__c, Overall_Rating__c, Comments__c
                    FROM Case_Feedback__c
                    WHERE Case__r.CaseNumber = :caseNumber
                    ORDER BY CreatedDate DESC
                    LIMIT 1
                ];
                if (!feedbacks.isEmpty()) {
                    Case_Feedback__c fb = feedbacks[0];
                    wrapper.technical = fb.Technical_Rating__c;
                    wrapper.communication = fb.Communication_Rating__c;
                    wrapper.speed = fb.Speed_Rating__c;
                    wrapper.overall = fb.Overall_Rating__c;
                    wrapper.comments = fb.Comments__c;
                    wrapper.exists = true;
                }
            }
        } catch (Exception e) {
            System.debug('Error getting feedback: ' + e.getMessage());
        }
        return wrapper;
    }

    @AuraEnabled
    public static String getPendingFeedbackCase() {
        try {
            Id accountId = getLoggedInUserAccountId();
            if (accountId != null) {
                // Get the most recently closed case for this account where feedback is not dismissed
                List<Case> cases = [
                    SELECT Id, CaseNumber 
                    FROM Case 
                    WHERE AccountId = :accountId 
                    AND Status = 'Closed' 
                    AND Feedback_Dismissed__c = false 
                    ORDER BY ClosedDate DESC NULLS LAST, LastModifiedDate DESC
                    LIMIT 1
                ];
                if (!cases.isEmpty()) {
                    // check if feedback already exists
                    List<Case_Feedback__c> feedbacks = [
                        SELECT Id FROM Case_Feedback__c WHERE Case__c = :cases[0].Id LIMIT 1
                    ];
                    if (feedbacks.isEmpty()) {
                        return cases[0].CaseNumber;
                    }
                }
            }
        } catch (Exception e) {
            System.debug('Error getting pending feedback case: ' + e.getMessage());
        }
        return null;
    }

    @AuraEnabled
    public static void dismissFeedback(String caseNumber) {
        try {
            if (String.isNotBlank(caseNumber)) {
                List<Case> cases = [SELECT Id, Feedback_Dismissed__c FROM Case WHERE CaseNumber = :caseNumber LIMIT 1];
                if (!cases.isEmpty()) {
                    cases[0].Feedback_Dismissed__c = true;
                    update cases[0];
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error dismissing feedback: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void updatePortalCase(String caseId, String category, String priority, String description) {
        try {
            Case c = [SELECT Id FROM Case WHERE Id = :caseId LIMIT 1];
            
            String resolvedType = 'Question';
            if (category == 'Technical Issue' || category == 'Technical' || category == 'Problem') {
                resolvedType = 'Problem';
            } else if (category == 'License Related') {
                resolvedType = 'Question';
            } else if (category == 'Billing') {
                resolvedType = 'Billing';
            } else {
                resolvedType = category;
            }
            
            String resolvedPriority = '6';
            if (priority == 'High') {
                resolvedPriority = '10';
            } else if (priority == 'Medium') {
                resolvedPriority = '6';
            } else if (priority == 'Low') {
                resolvedPriority = '3';
            } else if (priority == 'Critical') {
                resolvedPriority = 'Critical';
            } else {
                resolvedPriority = priority;
            }
            
            c.Type = resolvedType;
            c.Priority = resolvedPriority;
            c.Description = description;
            update c;
        } catch (Exception e) {
            throw new AuraHandledException('Error updating case: ' + e.getMessage());
        }
    }

    private static String formatFileSize(Decimal size) {
        if (size == null || size == 0) return '0 B';
        if (size < 1024) return size + ' B';
        if (size < 1024 * 1024) return (size / 1024).setScale(2) + ' KB';
        return (size / (1024 * 1024)).setScale(2) + ' MB';
    }

    @AuraEnabled
    public static void uploadFilesToCase(String caseId, List<FileUploadWrapper> files) {
        try {
            if (files != null && !files.isEmpty() && String.isNotBlank(caseId)) {
                List<ContentVersion> cvList = new List<ContentVersion>();
                for (FileUploadWrapper f : files) {
                    if (String.isNotBlank(f.base64Data)) {
                        cvList.add(new ContentVersion(
                            Title = f.name,
                            PathOnClient = f.name,
                            VersionData = EncodingUtil.base64Decode(f.base64Data),
                            FirstPublishLocationId = caseId
                        ));
                    }
                }
                if (!cvList.isEmpty()) {
                    insert cvList;
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error uploading files: ' + e.getMessage());
        }
    }
}