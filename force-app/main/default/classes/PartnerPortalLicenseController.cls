public without sharing class PartnerPortalLicenseController {

    private static Id getLoggedInUserAccountId() {
        try {
            User u = [SELECT Contact.AccountId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            return u.Contact.AccountId;
        } catch (Exception e) {
            return null;
        }
    }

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
        @AuraEnabled public String licenseType {get;set;}
        @ AuraEnabled public String serverName {get;set;}
        @AuraEnabled public String lastRenewalDate {get;set;}
        @AuraEnabled public String priorityLevel {get;set;}
        @AuraEnabled public Boolean isFeatured {get;set;}
        @AuraEnabled public List<String> features {get;set;}
        
        public DetailedRenewalWrapper() {
            this.features = new List<String>();
        }
        public DetailedRenewalWrapper(License__c lic, String contactName) {
            this.ascId = lic.Name;
            this.features = new List<String>();
            try {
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
            this.licenseType = 'IXM WEB Enterprise';
            this.serverName = (lic.Server__r != null && lic.Server__r.Name != null) ? lic.Server__r.Name : 'SERVER-019';
            
            if (lic.DateExpires__c != null) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                this.daysLeft = today.daysBetween(expDate);
                if (this.daysLeft < 0) this.daysLeft = 0;
                this.lastRenewalDate = lic.DateExpires__c.addYears(-1).format('yyyy-MM-dd');
            } else {
                this.daysLeft = 0;
                this.lastRenewalDate = '2025-05-18';
            }
            
            this.isCritical = this.daysLeft <= 10;
            if (this.isCritical) {
                this.alertMessage = 'Immediate action required - Renewal expires in ' + this.daysLeft + ' days';
                this.badgeClass = 'days-badge red-badge';
                this.cardClass = 'renewal-item-card critical-border';
                this.priorityLevel = 'Critical';
            } else if (this.daysLeft <= 30) {
                this.badgeClass = 'days-badge orange-badge';
                this.cardClass = 'renewal-item-card orange-border';
                this.priorityLevel = 'Medium';
            } else if (this.daysLeft <= 60) {
                this.badgeClass = 'days-badge blue-badge';
                this.cardClass = 'renewal-item-card blue-border';
                this.priorityLevel = 'Standard';
            } else {
                this.badgeClass = 'days-badge grey-badge';
                this.cardClass = 'renewal-item-card grey-border';
                this.priorityLevel = 'Standard';
            }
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

    public class RenewalPageData {
        @AuraEnabled public List<DetailedRenewalWrapper> renewals {get;set;}
        @AuraEnabled public List<StatWrapper> stats {get;set;}
    }

    @AuraEnabled(cacheable=true)
    public static RenewalPageData getDetailedRenewals() {
        RenewalPageData data = new RenewalPageData();
        data.renewals = new List<DetailedRenewalWrapper>();
        data.stats = new List<StatWrapper>();
        
        try {
            Id accountId = getLoggedInUserAccountId();
            List<License__c> licenses;
            
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Server__r.Name, Server__r.Account__c, Server__r.Account__r.Name,
                           (SELECT Id, FeatureName__c FROM License_Features__r)
                    FROM License__c
                    WHERE DateExpires__c != null
                    AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                    ORDER BY DateExpires__c ASC
                    LIMIT 50
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Server__r.Name, Server__r.Account__c, Server__r.Account__r.Name,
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

    @AuraEnabled(cacheable=true)
    public static List<LicenseWrapper> getUpcomingRenewals() {
        List<LicenseWrapper> results = new List<LicenseWrapper>();
        try {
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
}
