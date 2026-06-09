public without sharing class PartnerPortalCaseController {

    private static Id getLoggedInUserAccountId() {
        try {
            User u = [SELECT Contact.AccountId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            return u.Contact.AccountId;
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
            this.priority = c.Priority != null ? c.Priority : 'Medium';
            this.status = c.Status != null ? c.Status : 'New';
            this.subject = c.Subject != null ? c.Subject : 'Support Request';
            this.customer = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            this.server = c.Asset.Name != null ? c.Asset.Name : 'No Server';
            this.category = c.Type != null ? c.Type : 'General';
            this.assigned = c.Owner.Name != null ? c.Owner.Name : 'Unassigned';
            this.createdDate = c.CreatedDate != null ? c.CreatedDate.format('yyyy-MM-dd') : '';
            this.description = c.Description != null ? c.Description : '';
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
        @AuraEnabled public String lastModifiedDate {get;set;}
        @AuraEnabled public String assetId {get;set;}
        @AuraEnabled public String assetName {get;set;}
        @AuraEnabled public String assetSerialNumber {get;set;}
        @AuraEnabled public String assetStatus {get;set;}
        @AuraEnabled public List<FileWrapper> attachments {get;set;}
        
        public CaseDetailWrapper() {}
        public CaseDetailWrapper(Case c) {
            this.id = c.Id;
            this.caseNumber = c.CaseNumber;
            this.status = c.Status != null ? c.Status : '';
            this.customerAccount = c.Account.Name != null ? c.Account.Name : 'Unassigned';
            if (c.Priority == '1') {
                this.priority = 'Low';
            } else if (c.Priority == '2') {
                this.priority = 'Medium';
            } else if (c.Priority == '3') {
                this.priority = 'High';
            } else {
                this.priority = c.Priority != null ? c.Priority : '';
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
            this.description = c.Description != null ? c.Description : '';
            this.lastModifiedDate = c.LastModifiedDate != null ? c.LastModifiedDate.format('yyyy-MM-dd\'T\'HH:mm:ss.SSSZ') : '';
            this.assetId = c.AssetId;
            this.assetName = c.Asset != null && c.Asset.Name != null ? c.Asset.Name : '';
            this.assetSerialNumber = c.Asset != null && c.Asset.SerialNumber != null ? c.Asset.SerialNumber : '';
            this.assetStatus = c.Asset != null && c.Asset.Status != null ? c.Asset.Status : '';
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
        @AuraEnabled public String text {get;set;}
        @AuraEnabled public Integer likesCount {get;set;}
        @AuraEnabled public Boolean isLiked {get;set;}
        @AuraEnabled public List<FeedCommentWrapper> comments {get;set;}
        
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
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, ClosedDate, Description, IsClosed, LastModifiedDate
                    FROM Case
                    WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId
                    ORDER BY CreatedDate DESC
                    LIMIT 100
                ];
            } else {
                cases = [
                    SELECT Id, CaseNumber, Priority, Status, Subject, Account.Name, Asset.Name, Type, Owner.Name, CreatedDate, ClosedDate, Description, IsClosed, LastModifiedDate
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
            Integer openCases = 0;
            Integer progressCases = 0;
            Integer resolvedCases = 0;
            
            if (accountId != null) {
                totalCases = [SELECT Count() FROM Case WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                openCases = [SELECT Count() FROM Case WHERE Status = 'New' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                progressCases = [SELECT Count() FROM Case WHERE Status = 'Working' AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
                resolvedCases = [SELECT Count() FROM Case WHERE IsClosed = true AND (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId];
            } else {
                totalCases = [SELECT Count() FROM Case WHERE CreatedById = :userId];
                openCases = [SELECT Count() FROM Case WHERE Status = 'New' AND CreatedById = :userId];
                progressCases = [SELECT Count() FROM Case WHERE Status = 'Working' AND CreatedById = :userId];
                resolvedCases = [SELECT Count() FROM Case WHERE IsClosed = true AND CreatedById = :userId];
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
            
            String resolvedPriority = '2';
            if (String.isNotBlank(priority)) {
                if (priority.equalsIgnoreCase('High') || priority == '3') {
                    resolvedPriority = '3';
                } else if (priority.equalsIgnoreCase('Medium') || priority == '2') {
                    resolvedPriority = '2';
                } else if (priority.equalsIgnoreCase('Low') || priority == '1') {
                    resolvedPriority = '1';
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

            Case newCase = new Case(
                Subject = title,
                Type = resolvedType,
                Priority = resolvedPriority,
                Description = description,
                Origin = 'Web'
            );
            
            if (myContactId != null) {
                newCase.ContactId = myContactId;
            }
            
            if (String.isNotBlank(customerId) && !customerId.startsWith('MOCK_')) {
                newCase.AccountId = customerId;
            } else {
                Id myAccountId = getLoggedInUserAccountId();
                if (myAccountId != null) {
                    newCase.AccountId = myAccountId;
                }
            }
            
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

    @AuraEnabled(cacheable=true)
    public static CaseDetailWrapper getCaseDetails(String caseId) {
        try {
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                List<Case> cases = [
                    SELECT Id, CaseNumber, Status, Account.Name, Priority, Type, Reason, Origin, 
                           Contact.Name, Contact.Phone, Contact.Email, SuppliedEmail, SuppliedName, 
                           SuppliedCompany, SuppliedPhone, CreatedDate, ClosedDate, Subject, Description,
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
                w.text = text;
                w.likesCount = 0;
                w.isLiked = false;
                return w;
            }
        } catch (Exception e) {
            System.debug('Error in postCaseFeed: ' + e.getMessage());
        }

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
                    DateTime.now().format('M/d/yyyy, h:mm a'),
                    text
                );
            }
        } catch (Exception e) {
            System.debug('Error in postCaseComment: ' + e.getMessage());
        }

        return new FeedCommentWrapper(
            'MOCK_COMMENT_' + DateTime.now().getTime(),
            'You (Portal Partner)',
            DateTime.now().format('M/d/yyyy, h:mm a'),
            text
        );
    }

    @AuraEnabled
    public static void closePortalCase(String caseId, String reason, String comment) {
        try {
            if (String.isNotBlank(caseId) && !caseId.startsWith('MOCK_')) {
                Case c = [SELECT Id, ContactId, Cause_Code__c, Defect_Code__c, Reason FROM Case WHERE Id = :caseId LIMIT 1];
                c.Status = 'Closed';
                
                if (String.isNotBlank(reason)) {
                    c.Reason = reason;
                    c.Close_Reason__c = reason;
                }
                if (String.isNotBlank(comment)) {
                    c.Close_Comment__c = comment;
                }
                
                if (c.ContactId == null) {
                    User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
                    if (u.ContactId != null) {
                        c.ContactId = u.ContactId;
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
            
            String resolvedPriority = 'Medium';
            if (priority == 'High') {
                resolvedPriority = '3';
            } else if (priority == 'Medium') {
                resolvedPriority = '2';
            } else if (priority == 'Low') {
                resolvedPriority = '1';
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
