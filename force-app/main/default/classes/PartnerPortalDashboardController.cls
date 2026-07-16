public without sharing class PartnerPortalDashboardController {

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

    private static Integer getOpenRmaCount(Id accountId, Id userId) {
        Set<String> openRmaStatuses = new Set<String>{
            'Initiated',
            'Device Received',
            'Under Reapir',
            'Under Repaired',
            'Under Burning',
            'Replacement',
            'RMA On Hold'
        };

        if (accountId != null) {
            return [
                SELECT Count()
                FROM Case
                WHERE IsClosed = false
                AND CreatedById = :userId
                AND (AccountId = :accountId OR Account.ParentId = :accountId)
                AND (
                    RMA_Number__c != null
                    OR custom_rma_number__c != null
                )
                AND (
                    RMA_Status__c IN :openRmaStatuses
                    OR custom_rma_status__c IN :openRmaStatuses
                )
            ];
        }

        return [
            SELECT Count()
            FROM Case
            WHERE IsClosed = false
            AND CreatedById = :userId
            AND (
                RMA_Number__c != null
                OR custom_rma_number__c != null
            )
            AND (
                RMA_Status__c IN :openRmaStatuses
                OR custom_rma_status__c IN :openRmaStatuses
            )
        ];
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

    public class ChartDataWrapper {
        @AuraEnabled public List<Integer> caseStatusCounts {get;set;}
        @AuraEnabled public List<String> caseStatusLabels {get;set;}
        @AuraEnabled public List<String> barLabels {get;set;}
        @AuraEnabled public List<Integer> totalServers {get;set;}
        @AuraEnabled public List<Integer> activeServers {get;set;}
        @AuraEnabled public List<Integer> licenseExpiryCounts {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static List<StatWrapper> getPortalDashboardStats() {
        List<StatWrapper> stats = new List<StatWrapper>();
        if (UserInfo.getUserType() == 'Guest') {
            stats.add(new StatWrapper('Total Customers', '0', 'standard:groups', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Total Servers', '0', 'standard:server', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active Licenses', '0', 'standard:key', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Expiring Soon', '0', 'standard:error', 'icon-box icon-box-red'));
            stats.add(new StatWrapper('Open Cases', '0', 'standard:case', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Open RMA', '0', 'standard:task2', 'icon-box icon-box-purple'));
            return stats;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            
            Integer totalServers = 0;
            Integer totalCustomers = 0;
            Integer activeLicenses = 0;
            Integer openCases = 0;
            Integer openRmaCount = 0;
            Integer expiringSoon = 0;
            
            Id userId = UserInfo.getUserId();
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
                openCases = [SELECT Count() FROM Case WHERE Status = 'Open' AND AccountId = :accountId AND CreatedById = :userId];
                expiringSoon = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND DateExpires__c <= :DateTime.now().addDays(30) AND (Server__r.Account__c = :accountId OR Server__r.Account__c IN :relatedEndUserIds)];
                openRmaCount = getOpenRmaCount(accountId, userId);
            } else {
                totalServers = [SELECT Count() FROM Server__c];
                // Fallback for internal/admin users: count all end-user accounts
                totalCustomers = [SELECT Count() FROM Account WHERE Type != 'Partner' AND ParentId != null];
                activeLicenses = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now()];
                openCases = [SELECT Count() FROM Case WHERE Status = 'Open' AND CreatedById = :userId];
                expiringSoon = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND DateExpires__c <= :DateTime.now().addDays(30)];
                openRmaCount = getOpenRmaCount(null, userId);
            }
            
            stats.add(new StatWrapper('Total Customers', String.valueOf(totalCustomers), 'standard:groups', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Total Servers', String.valueOf(totalServers), 'standard:server', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active Licenses', String.valueOf(activeLicenses), 'standard:key', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Expiring Soon', String.valueOf(expiringSoon), 'standard:error', 'icon-box icon-box-red'));
            stats.add(new StatWrapper('Open Cases', String.valueOf(openCases), 'standard:case', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Open RMA', String.valueOf(openRmaCount), 'standard:task2', 'icon-box icon-box-purple'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            // Fallback stats (0 values if there is no data/error)
            stats.add(new StatWrapper('Total Customers', '0', 'standard:groups', 'icon-box icon-box-green'));
            stats.add(new StatWrapper('Total Servers', '0', 'standard:server', 'icon-box icon-box-orange'));
            stats.add(new StatWrapper('Active Licenses', '0', 'standard:key', 'icon-box icon-box-blue'));
            stats.add(new StatWrapper('Expiring Soon', '0', 'standard:error', 'icon-box icon-box-red'));
            stats.add(new StatWrapper('Open Cases', '0', 'standard:case', 'icon-box icon-box-yellow'));
            stats.add(new StatWrapper('Open RMA', '0', 'standard:task2', 'icon-box icon-box-purple'));
        }
        return stats;
    }

    @AuraEnabled(cacheable=true)
    public static ChartDataWrapper getDashboardChartData(Integer year) {
        ChartDataWrapper wrapper = new ChartDataWrapper();
        if (year == null) {
            year = Date.today().year();
        }
        if (UserInfo.getUserType() == 'Guest') {
            wrapper.caseStatusLabels = new List<String>{ 'Open', 'Closed', 'Pending', 'Resolved' };
            wrapper.caseStatusCounts = new List<Integer>{ 0, 0, 0, 0 };
            wrapper.barLabels = new List<String>{ 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' };
            wrapper.licenseExpiryCounts = new List<Integer>{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
            return wrapper;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            
            // Get all active case status values & labels from Case Status Picklist
            List<String> statusLabels = new List<String>();
            List<String> statusValues = new List<String>();
            Map<String, String> valueToLabelMap = new Map<String, String>();
            Map<String, Integer> statusCountsMap = new Map<String, Integer>();
            
            for (Schema.PicklistEntry ple : Schema.SObjectType.Case.fields.Status.getPicklistValues()) {
                if (ple.isActive()) {
                    String val = ple.getValue();
                    String label = ple.getLabel();
                    statusLabels.add(label);
                    statusValues.add(val);
                    valueToLabelMap.put(val, label);
                    statusCountsMap.put(val, 0);
                }
            }
            
            Id userId = UserInfo.getUserId();
            List<AggregateResult> caseStats;
            if (accountId != null) {
                caseStats = [
                    SELECT Status, Count(Id) cnt 
                    FROM Case 
                    WHERE (AccountId = :accountId OR Account.ParentId = :accountId) AND CreatedById = :userId
                    GROUP BY Status
                ];
            } else {
                caseStats = [
                    SELECT Status, Count(Id) cnt 
                    FROM Case 
                    WHERE CreatedById = :userId
                    GROUP BY Status
                ];
            }
            
            for (AggregateResult ar : caseStats) {
                String statusVal = (String)ar.get('Status');
                Integer cnt = (Integer)ar.get('cnt');
                if (statusVal != null) {
                    if (!statusCountsMap.containsKey(statusVal)) {
                        statusCountsMap.put(statusVal, 0);
                        if (!valueToLabelMap.containsKey(statusVal)) {
                            valueToLabelMap.put(statusVal, statusVal);
                            statusLabels.add(statusVal);
                            statusValues.add(statusVal);
                        }
                    }
                    statusCountsMap.put(statusVal, statusCountsMap.get(statusVal) + cnt);
                }
            }
            
            // Build the parallel lists of labels and counts
            List<String> finalLabels = new List<String>();
            List<Integer> finalCounts = new List<Integer>();
            for (String val : statusValues) {
                finalLabels.add(valueToLabelMap.get(val));
                finalCounts.add(statusCountsMap.get(val));
            }
            
            wrapper.caseStatusLabels = finalLabels;
            wrapper.caseStatusCounts = finalCounts;
            
            // Bar Chart Data: License Expiry Trends
            wrapper.barLabels = new List<String>{ 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' };
            wrapper.licenseExpiryCounts = new List<Integer>{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
            
            List<AggregateResult> licenseExpirations;
            if (accountId != null) {
                Set<Id> relatedEndUserIds = new Set<Id>();
                for (Partner_Enduser_Relationship__c rel : [
                    SELECT End_User_Account__c
                    FROM Partner_Enduser_Relationship__c
                    WHERE Partner_Account__c = :accountId AND End_User_Account__c != null
                ]) {
                    relatedEndUserIds.add(rel.End_User_Account__c);
                }
                
                licenseExpirations = [
                    SELECT CALENDAR_MONTH(DateExpires__c) mth, Count(Id) cnt 
                    FROM License__c 
                    WHERE CALENDAR_YEAR(DateExpires__c) = :year 
                    AND (Server__r.Account__c = :accountId OR Server__r.Account__c IN :relatedEndUserIds)
                    GROUP BY CALENDAR_MONTH(DateExpires__c)
                ];
            } else {
                licenseExpirations = [
                    SELECT CALENDAR_MONTH(DateExpires__c) mth, Count(Id) cnt 
                    FROM License__c 
                    WHERE CALENDAR_YEAR(DateExpires__c) = :year 
                    GROUP BY CALENDAR_MONTH(DateExpires__c)
                ];
            }
            
            for (AggregateResult ar : licenseExpirations) {
                Integer mth = (Integer)ar.get('mth');
                Integer cnt = (Integer)ar.get('cnt');
                if (mth != null && mth >= 1 && mth <= 12) {
                    wrapper.licenseExpiryCounts[mth - 1] = cnt;
                }
            }
        } catch (Exception e) {
            System.debug('Error in getDashboardChartData: ' + e.getMessage());
            wrapper.caseStatusLabels = new List<String>{ 'Open', 'Closed', 'Pending', 'Resolved' };
            wrapper.caseStatusCounts = new List<Integer>{ 0, 0, 0, 0 };
            wrapper.barLabels = new List<String>{ 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' };
            wrapper.licenseExpiryCounts = new List<Integer>{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
        }
        return wrapper;
    }

    public class AlertWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String title {get;set;}
        @AuraEnabled public String timeAgo {get;set;} // Maps to time in JS
        @AuraEnabled public String severity {get;set;}
        @AuraEnabled public String icon {get;set;}
        @AuraEnabled public String containerClass {get;set;}
        @AuraEnabled public String badgeClass {get;set;}
        
        public AlertWrapper(String id, String title, String timeAgo, String severity, String icon, String containerClass, String badgeClass) {
            this.id = id;
            this.title = title;
            this.timeAgo = timeAgo;
            this.severity = severity;
            this.icon = icon;
            this.containerClass = containerClass;
            this.badgeClass = badgeClass;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<AlertWrapper> getPortalDashboardAlerts() {
        List<AlertWrapper> alerts = new List<AlertWrapper>();
        if (UserInfo.getUserType() == 'Guest') {
            return alerts;
        }
        try {
            Id accountId = getLoggedInUserAccountId();
            
            // 1. Expiring soon Licenses
            List<License__c> expiringLicenses;
            if (accountId != null) {
                expiringLicenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Account__r.Name
                    FROM License__c
                    WHERE DateExpires__c >= :DateTime.now()
                    AND DateExpires__c <= :DateTime.now().addDays(30)
                    AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                    ORDER BY DateExpires__c ASC
                    LIMIT 2
                ];
            } else {
                expiringLicenses = [
                    SELECT Id, Name, DateExpires__c, Server__r.Account__r.Name
                    FROM License__c
                    WHERE DateExpires__c >= :DateTime.now()
                    AND DateExpires__c <= :DateTime.now().addDays(30)
                    ORDER BY DateExpires__c ASC
                    LIMIT 2
                ];
            }
            
            for (License__c lic : expiringLicenses) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                Integer daysLeft = today.daysBetween(expDate);
                if (daysLeft < 0) daysLeft = 0;
                
                String customerName = lic.Server__r.Account__r.Name != null ? lic.Server__r.Account__r.Name : 'Unassigned';
                String title = 'License ' + lic.Name + ' (ASC) for ' + customerName + ' expires in ' + daysLeft + ' days';
                
                if (daysLeft <= 10) {
                    alerts.add(new AlertWrapper(
                        lic.Id,
                        title,
                        'Action required',
                        'high',
                        'utility:error',
                        'alert-banner-red alert-banner-high',
                        'badge badge-red'
                    ));
                } else {
                    alerts.add(new AlertWrapper(
                        lic.Id,
                        title,
                        'Expiring soon',
                        'medium',
                        'utility:warning',
                        'alert-banner-orange alert-banner-medium',
                        'badge badge-orange'
                    ));
                }
            }
            
            // 2. High priority open cases
            List<Case> openCases;
            if (accountId != null) {
                openCases = [
                    SELECT Id, CaseNumber, Subject, Priority, CreatedDate
                    FROM Case
                    WHERE IsClosed = false
                    AND Priority = 'High'
                    AND AccountId = :accountId
                    ORDER BY CreatedDate DESC
                    LIMIT 2
                ];
            } else {
                openCases = [
                    SELECT Id, CaseNumber, Subject, Priority, CreatedDate
                    FROM Case
                    WHERE IsClosed = false
                    AND Priority = 'High'
                    ORDER BY CreatedDate DESC
                    LIMIT 2
                ];
            }
            
            for (Case c : openCases) {
                String title = 'High Priority Ticket #' + c.CaseNumber + ' (' + c.Subject + ') is unresolved';
                alerts.add(new AlertWrapper(
                    c.Id,
                    title,
                    'Open Ticket',
                    'high',
                    'utility:error',
                    'alert-banner-red alert-banner-high',
                    'badge badge-red'
                ));
            }
            
            // 3. Inactive/Pending Servers
            List<Server__c> inactiveServers;
            if (accountId != null) {
                inactiveServers = [
                    SELECT Id, Name, ServerId__c, Account__r.Name
                    FROM Server__c
                    WHERE IsActive__c = false
                    AND (Account__c = :accountId OR Account__r.ParentId = :accountId)
                    ORDER BY CreatedDate DESC
                    LIMIT 2
                ];
            } else {
                inactiveServers = [
                    SELECT Id, Name, ServerId__c, Account__r.Name
                    FROM Server__c
                    WHERE IsActive__c = false
                    ORDER BY CreatedDate DESC
                    LIMIT 2
                ];
            }
            
            for (Server__c srv : inactiveServers) {
                String srvIdStr = srv.ServerId__c != null ? String.valueOf(srv.ServerId__c) : srv.Name;
                String title = 'Server ' + srv.Name + ' (ID: ' + srvIdStr + ') validation is pending';
                alerts.add(new AlertWrapper(
                    srv.Id,
                    title,
                    'Pending activation',
                    'medium',
                    'utility:warning',
                    'alert-banner-orange alert-banner-medium',
                    'badge badge-orange'
                ));
            }
            
        } catch (Exception e) {
            System.debug('Error in getPortalDashboardAlerts: ' + e.getMessage());
        }
        
        // Prioritize and limit to exactly/at most 2 alerts
        List<AlertWrapper> finalAlerts = new List<AlertWrapper>();
        
        // 1. Add High severity alerts
        for (AlertWrapper a : alerts) {
            if (a.severity == 'high') {
                finalAlerts.add(a);
                if (finalAlerts.size() == 2) {
                    break;
                }
            }
        }
        
        // 2. Fill the remaining spots with Medium/other severity alerts
        if (finalAlerts.size() < 2) {
            for (AlertWrapper a : alerts) {
                if (a.severity != 'high') {
                    finalAlerts.add(a);
                    if (finalAlerts.size() == 2) {
                        break;
                    }
                }
            }
        }
        
        return finalAlerts;
    }

    public class CaseWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String caseNumber {get;set;}
        @AuraEnabled public String subject {get;set;}
        @AuraEnabled public String priority {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String dateCreated {get;set;}
        @AuraEnabled public String assignedTo {get;set;}
        @AuraEnabled public String priorityBadgeClass {get;set;}
        @AuraEnabled public String statusBadgeClass {get;set;}
    }

    public class LicenseWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String serverName {get;set;}
        @AuraEnabled public String expiryDate {get;set;}
        @AuraEnabled public Integer daysLeft {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public String statusBadgeClass {get;set;}
    }

    public class ServerWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String serverId {get;set;}
        @AuraEnabled public String environment {get;set;}
        @AuraEnabled public Boolean isActive {get;set;}
        @AuraEnabled public String statusLabel {get;set;}
        @AuraEnabled public String statusBadgeClass {get;set;}
    }

    public class EndUserDashboardData {
        @AuraEnabled public Integer serverCount {get;set;}
        @AuraEnabled public Integer activeLicenseCount {get;set;}
        @AuraEnabled public Integer openTicketCount {get;set;}
        @AuraEnabled public Integer resolvedTicketCount {get;set;}
        @AuraEnabled public List<CaseWrapper> tickets {get;set;}
        @AuraEnabled public List<LicenseWrapper> licenses {get;set;}
        @AuraEnabled public List<ServerWrapper> servers {get;set;}
        @AuraEnabled public Boolean isEndUser {get;set;}
        @AuraEnabled public String errorMessage {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static EndUserDashboardData getEndUserDashboardData() {
        EndUserDashboardData data = new EndUserDashboardData();
        data.tickets = new List<CaseWrapper>();
        data.licenses = new List<LicenseWrapper>();
        data.servers = new List<ServerWrapper>();
        
        if (UserInfo.getUserType() == 'Guest') {
            data.isEndUser = false;
            data.serverCount = 0;
            data.activeLicenseCount = 0;
            data.openTicketCount = 0;
            data.resolvedTicketCount = 0;
            return data;
        }
        
        try {
            User u = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            Id contactId = u.ContactId;
            Id accountId = null;
            Id parentAccountId = null;

            if (contactId != null) {
                List<Contact> contacts = [SELECT AccountId, Account.ParentId FROM Contact WHERE Id = :contactId LIMIT 1];
                if (!contacts.isEmpty()) {
                    accountId = contacts[0].AccountId;
                    parentAccountId = contacts[0].Account.ParentId;
                }
            }

            data.isEndUser = (accountId != null && parentAccountId != null);
            data.errorMessage = 'AccountId: ' + accountId + ' | ParentId: ' + parentAccountId + ' | UserType: ' + UserInfo.getUserType() + ' | UserId: ' + UserInfo.getUserId();

            if (accountId != null) {
                // Query counts
                data.serverCount = [SELECT Count() FROM Server__c WHERE Account__c = :accountId];
                data.activeLicenseCount = [SELECT Count() FROM License__c WHERE DateExpires__c >= :DateTime.now() AND Server__r.Account__c = :accountId];
                data.openTicketCount = [SELECT Count() FROM Case WHERE Status = 'Open' AND AccountId = :accountId AND CreatedById = :UserInfo.getUserId()];
                data.resolvedTicketCount = [SELECT Count() FROM Case WHERE (IsClosed = true OR Status = 'Resolved') AND AccountId = :accountId AND CreatedById = :UserInfo.getUserId()];
                
                // Query lists
                // 1. Cases
                Id userId = UserInfo.getUserId();
                List<Case> casesList = [SELECT Id, CaseNumber, Subject, Priority, Status, CreatedDate, Owner.Name FROM Case WHERE AccountId = :accountId AND CreatedById = :userId ORDER BY CreatedDate DESC LIMIT 50];
                for (Case c : casesList) {
                    CaseWrapper cw = new CaseWrapper();
                    cw.id = c.Id;
                    cw.caseNumber = c.CaseNumber;
                    cw.subject = c.Subject;
                    cw.status = c.Status;
                    cw.dateCreated = c.CreatedDate.format('yyyy-MM-dd');
                    cw.assignedTo = c.Owner.Name;
                    
                    // Map priority
                    String p = c.Priority;
                    if (String.isNotBlank(p)) {
                        if (p == 'High' || p == 'Critical') {
                            cw.priority = 'High';
                            cw.priorityBadgeClass = 'badge badge-red';
                        } else if (p == 'Medium') {
                            cw.priority = 'Medium';
                            cw.priorityBadgeClass = 'badge badge-orange';
                        } else if (p == 'Low') {
                            cw.priority = 'Low';
                            cw.priorityBadgeClass = 'badge badge-blue';
                        } else {
                            try {
                                Integer pNum = Integer.valueOf(p);
                                if (pNum >= 7 && pNum <= 10) {
                                    cw.priority = 'High';
                                    cw.priorityBadgeClass = 'badge badge-red';
                                } else if (pNum >= 4 && pNum <= 6) {
                                    cw.priority = 'Medium';
                                    cw.priorityBadgeClass = 'badge badge-orange';
                                } else {
                                    cw.priority = 'Low';
                                    cw.priorityBadgeClass = 'badge badge-blue';
                                }
                            } catch (Exception ex) {
                                cw.priority = p;
                                cw.priorityBadgeClass = 'badge badge-blue';
                            }
                        }
                    } else {
                        cw.priority = 'Medium';
                        cw.priorityBadgeClass = 'badge badge-orange';
                    }
                    
                    // Map status badge class
                    if (c.Status == 'Closed') {
                        cw.statusBadgeClass = 'status-badge status-closed';
                    } else if (c.Status == 'Resolved') {
                        cw.statusBadgeClass = 'status-badge status-resolved';
                    } else if (c.Status == 'Working' || c.Status == 'Pending' || c.Status == 'In Progress' || c.Status == 'On Hold') {
                        cw.status = 'In Progress';
                        cw.statusBadgeClass = 'status-badge status-in-progress';
                    } else {
                        cw.status = 'Open';
                        cw.statusBadgeClass = 'status-badge status-open';
                    }
                    data.tickets.add(cw);
                }
                
                // 2. Licenses
                List<License__c> licList = [SELECT Id, Name, Server__r.Name, DateExpires__c FROM License__c WHERE Server__r.Account__c = :accountId ORDER BY DateExpires__c DESC LIMIT 50];
                for (License__c lic : licList) {
                    LicenseWrapper lw = new LicenseWrapper();
                    lw.id = lic.Id;
                    lw.name = lic.Name;
                    lw.serverName = lic.Server__r.Name;
                    lw.expiryDate = lic.DateExpires__c != null ? lic.DateExpires__c.format('yyyy-MM-dd') : '';
                    if (lic.DateExpires__c != null) {
                        Date today = Date.today();
                        Date expDate = lic.DateExpires__c.date();
                        lw.daysLeft = today.daysBetween(expDate);
                        if (lw.daysLeft < 0) lw.daysLeft = 0;
                    } else {
                        lw.daysLeft = 0;
                    }
                    
                    if (lic.DateExpires__c >= DateTime.now()) {
                        lw.status = 'Active';
                        lw.statusBadgeClass = 'status-badge status-active';
                    } else {
                        lw.status = 'Expired';
                        lw.statusBadgeClass = 'status-badge status-expired';
                    }
                    data.licenses.add(lw);
                }
                
                // 3. Servers
                List<Server__c> srvList = [SELECT Id, Name, ServerId__c, ServerEnvironment__c, IsActive__c FROM Server__c WHERE Account__c = :accountId ORDER BY CreatedDate DESC LIMIT 50];
                for (Server__c srv : srvList) {
                    ServerWrapper sw = new ServerWrapper();
                    sw.id = srv.Id;
                    sw.name = srv.Name;
                    sw.serverId = srv.ServerId__c != null ? String.valueOf(srv.ServerId__c.intValue()) : srv.Name;
                    
                    if (srv.ServerEnvironment__c == '0') {
                        sw.environment = 'Staging';
                    } else if (srv.ServerEnvironment__c == '1') {
                        sw.environment = 'Production';
                    } else if (srv.ServerEnvironment__c == '2') {
                        sw.environment = 'Development';
                    } else if (srv.ServerEnvironment__c == '3') {
                        sw.environment = 'Testing';
                    } else if (srv.ServerEnvironment__c != null) {
                        sw.environment = srv.ServerEnvironment__c;
                    } else {
                        sw.environment = 'Production';
                    }
                    
                    sw.isActive = srv.IsActive__c;
                    sw.statusLabel = srv.IsActive__c ? 'Active' : 'Inactive';
                    sw.statusBadgeClass = srv.IsActive__c ? 'status-badge status-active' : 'status-badge status-expired';
                    data.servers.add(sw);
                }
            } else {
                data.serverCount = 0;
                data.activeLicenseCount = 0;
                data.openTicketCount = 0;
                data.resolvedTicketCount = 0;
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            data.errorMessage = e.getMessage() + ' - ' + e.getStackTraceString();
            data.serverCount = 0;
            data.activeLicenseCount = 0;
            data.openTicketCount = 0;
            data.resolvedTicketCount = 0;
        }
        
        return data;
    }
    
    @TestVisible
    private static void fillMockEndUserData(EndUserDashboardData data) {
        data.isEndUser = true;
        data.serverCount = 3;
        data.activeLicenseCount = 5;
        data.openTicketCount = 2;
        data.resolvedTicketCount = 12;
        if (data.tickets == null) {
            data.tickets = new List<CaseWrapper>();
        }
        if (data.licenses == null) {
            data.licenses = new List<LicenseWrapper>();
        }
        if (data.servers == null) {
            data.servers = new List<ServerWrapper>();
        }
        
        // Mock Cases
        String[] mockSubjects = new String[]{
            'Device connectivity issue',
            'License activation help',
            'Server configuration question',
            'Network latency concerns',
            'Device limit increase request'
        };
        String[] mockPriorities = new String[]{'High', 'Medium', 'Low', 'Medium', 'High'};
        String[] mockStatuses = new String[]{'In Progress', 'Open', 'Resolved', 'Closed', 'Resolved'};
        String[] mockDates = new String[]{'2026-05-06', '2026-05-05', '2026-05-01', '2026-04-28', '2026-04-25'};
        String[] mockOwners = new String[]{'Support Team', 'Tech Support', 'Support Team', 'Network Team', 'Sales Team'};
        
        for (Integer i = 0; i < 5; i++) {
            CaseWrapper cw = new CaseWrapper();
            cw.id = 'MOCK_TKT_' + i;
            cw.caseNumber = 'TKT-00' + (i + 1);
            cw.subject = mockSubjects[i];
            cw.priority = mockPriorities[i];
            cw.status = mockStatuses[i];
            cw.dateCreated = mockDates[i];
            cw.assignedTo = mockOwners[i];
            
            if (cw.priority == 'High') {
                cw.priorityBadgeClass = 'badge badge-red';
            } else if (cw.priority == 'Medium') {
                cw.priorityBadgeClass = 'badge badge-orange';
            } else {
                cw.priorityBadgeClass = 'badge badge-blue';
            }
            
            if (cw.status == 'Closed') {
                cw.statusBadgeClass = 'status-badge status-closed';
            } else if (cw.status == 'Resolved') {
                cw.statusBadgeClass = 'status-badge status-resolved';
            } else if (cw.status == 'In Progress') {
                cw.statusBadgeClass = 'status-badge status-in-progress';
            } else {
                cw.statusBadgeClass = 'status-badge status-open';
            }
            data.tickets.add(cw);
        }
        
        // Mock Licenses
        for (Integer i = 0; i < 5; i++) {
            LicenseWrapper lw = new LicenseWrapper();
            lw.id = 'MOCK_LIC_' + i;
            lw.name = 'LIC-100' + (i + 1);
            lw.serverName = 'SERVER-0' + (i + 1);
            lw.expiryDate = '2026-10-12';
            lw.daysLeft = 120 - (i * 20);
            lw.status = lw.daysLeft > 0 ? 'Active' : 'Expired';
            lw.statusBadgeClass = lw.daysLeft > 0 ? 'status-badge status-active' : 'status-badge status-expired';
            data.licenses.add(lw);
        }
        
        // Mock Servers
        for (Integer i = 0; i < 3; i++) {
            ServerWrapper sw = new ServerWrapper();
            sw.id = 'MOCK_SRV_' + i;
            sw.name = 'SERVER-0' + (i + 1);
            sw.serverId = 'SRV-880' + (i + 1);
            sw.environment = i == 2 ? 'Staging' : 'Production';
            sw.isActive = i == 2 ? false : true;
            sw.statusLabel = sw.isActive ? 'Active' : 'Inactive';
            sw.statusBadgeClass = sw.isActive ? 'status-badge status-active' : 'status-badge status-expired';
            data.servers.add(sw);
        }
    }
}