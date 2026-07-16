public without sharing class PartnerPortalLicenseController {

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
        @AuraEnabled public String  ascId              {get;set;}
        @AuraEnabled public String  licenseId          {get;set;}
        @AuraEnabled public String  customer           {get;set;}
        @AuraEnabled public String  expiryDate         {get;set;}
        @AuraEnabled public String  contact            {get;set;}
        @AuraEnabled public Integer daysLeft           {get;set;}
        @AuraEnabled public String  badgeClass         {get;set;}
        @AuraEnabled public String  cardClass          {get;set;}
        @AuraEnabled public Boolean isCritical         {get;set;}
        @AuraEnabled public String  alertMessage       {get;set;}
        @AuraEnabled public String  licenseType        {get;set;}
        @AuraEnabled public String  serverName         {get;set;}
        @AuraEnabled public String  moduleName         {get;set;}
        @AuraEnabled public String  licenseKey         {get;set;}
        @AuraEnabled public String  lastRenewalDate    {get;set;}
        @AuraEnabled public String  priorityLevel      {get;set;}
        @AuraEnabled public Boolean isFeatured         {get;set;}
        @AuraEnabled public List<String> features      {get;set;}
        @AuraEnabled public Integer renewalWindowMonths {get;set;}
        @AuraEnabled public Boolean canInitiateRenewal {get;set;}
        @AuraEnabled public Boolean hasOpportunity     {get;set;}
        @AuraEnabled public String  opportunityId      {get;set;}
        @AuraEnabled public String  opportunityName    {get;set;}
        @AuraEnabled public Boolean hasCase            {get;set;}
        
        public DetailedRenewalWrapper() {
            this.features = new List<String>();
        }
        public DetailedRenewalWrapper(License__c lic, String contactName, Opportunity existingOpp, Boolean caseExists) {
            this.ascId             = lic.Name;
            this.licenseId         = lic.Id;
            this.renewalWindowMonths = (lic.Renewal_Opportunity_Window__c != null)
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                : ASCRenewalOpportunityBatch.DEFAULT_WINDOW_MONTHS;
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
            this.contact = contactName != null ? contactName : 'Unassigned';
            this.licenseType = lic.LicenseTypeName__c != null ? lic.LicenseTypeName__c : 'Unassigned';
            this.serverName = (lic.Server__r != null && lic.Server__r.Name != null) ? lic.Server__r.Name : 'Unassigned';
            this.moduleName = lic.ModuleName__c != null ? lic.ModuleName__c : 'Unassigned';
            this.licenseKey = lic.LicenseKey__c != null ? lic.LicenseKey__c : 'N/A';
            
            if (lic.DateExpires__c != null) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                this.daysLeft = today.daysBetween(expDate);
                if (this.daysLeft < 0) this.daysLeft = 0;
            } else {
                this.daysLeft = 0;
            }
            this.lastRenewalDate = '-';
            
            // compute whether this license is within its configured renewal window
            Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null)
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                : ASCRenewalOpportunityBatch.DEFAULT_WINDOW_MONTHS;
            this.renewalWindowMonths = windowMonths;
            Date todayCheck = Date.today();
            this.hasCase = caseExists;
            this.canInitiateRenewal = (lic.DateExpires__c != null) && (lic.DateExpires__c.date() <= todayCheck.addMonths(windowMonths)) && !this.hasCase;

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
            // ── Opportunity status (populated by getDetailedRenewals) ─────────
            this.hasOpportunity  = (existingOpp != null);
            this.opportunityId   = (existingOpp != null) ? existingOpp.Id   : null;
            this.opportunityName = (existingOpp != null) ? existingOpp.Name  : null;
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
            Date today = Date.today();
            Date maxFutureDate = today.addMonths(24);
            List<License__c> licenses;
            
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Renewal_Opportunity_Window__c, LicenseTypeName__c, ModuleName__c, LicenseKey__c,
                           Server__r.Name, Server__r.Account__c, Server__r.Account__r.Name,
                           (SELECT Id, FeatureName__c FROM License_Features__r)
                    FROM License__c
                    WHERE DateExpires__c != null
                      AND DateExpires__c >= TODAY
                      AND DateExpires__c <= :maxFutureDate
                      AND (Server__r.Account__c = :accountId OR Server__r.Account__r.ParentId = :accountId)
                    ORDER BY DateExpires__c ASC
                    LIMIT 50
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Renewal_Opportunity_Window__c, LicenseTypeName__c, ModuleName__c, LicenseKey__c,
                           Server__r.Name, Server__r.Account__c, Server__r.Account__r.Name,
                           (SELECT Id, FeatureName__c FROM License_Features__r)
                    FROM License__c
                    WHERE DateExpires__c != null
                      AND DateExpires__c >= TODAY
                      AND DateExpires__c <= :maxFutureDate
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
            
            // ── Pre-collect eligible license IDs so we can bulk-query Opportunities ──
            Set<Id> eligibleLicIds = new Set<Id>();
            Set<String> expectedCaseSubjects = new Set<String>();
            for (License__c lic : licenses) {
                Date expDate = lic.DateExpires__c != null ? lic.DateExpires__c.date() : null;
                if (expDate == null) continue;
                Integer wm = (lic.Renewal_Opportunity_Window__c != null && lic.Renewal_Opportunity_Window__c > 0)
                    ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                    : ASCRenewalOpportunityBatch.DEFAULT_WINDOW_MONTHS;
                if (expDate <= today.addMonths(wm)) {
                    eligibleLicIds.add(lic.Id);
                    if (lic.Name != null) {
                        expectedCaseSubjects.add('Renewal Case - ' + lic.Name);
                    }
                }
            }
            Map<Id, Opportunity> licenseToOppMap = new Map<Id, Opportunity>();
            if (!eligibleLicIds.isEmpty()) {
                for (Opportunity opp : [
                    SELECT Id, Name, License__c
                    FROM Opportunity
                    WHERE License__c IN :eligibleLicIds
                      AND Type = 'Existing Business'
                      AND StageName != 'Closed Lost'
                ]) {
                    if (opp.License__c != null && !licenseToOppMap.containsKey(opp.License__c)) {
                        licenseToOppMap.put(opp.License__c, opp);
                    }
                }
            }

            Set<String> existingCaseSubjects = new Set<String>();
            if (!expectedCaseSubjects.isEmpty()) {
                for (Case c : [SELECT Subject FROM Case WHERE Subject IN :expectedCaseSubjects AND IsClosed = false]) {
                    if (c.Subject != null) {
                        existingCaseSubjects.add(c.Subject);
                    }
                }
            }

            Integer criticalCount = 0;
            Integer upcomingCount = 0;
            Integer totalCount = 0;
            
            for (License__c lic : licenses) {
                Date expiryDate = lic.DateExpires__c != null ? lic.DateExpires__c.date() : null;
                Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null && lic.Renewal_Opportunity_Window__c > 0)
                    ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                    : ASCRenewalOpportunityBatch.DEFAULT_WINDOW_MONTHS;

                if (expiryDate == null) {
                    continue;
                }
                Date windowCutoff = today.addMonths(windowMonths);
                if (expiryDate > windowCutoff) {
                    continue;
                }

                String contactName = accountToContactMap.get(lic.Server__r.Account__c);
                Boolean caseExists = false;
                if (lic.Name != null && existingCaseSubjects.contains('Renewal Case - ' + lic.Name)) {
                    caseExists = true;
                }
                DetailedRenewalWrapper wrapper = new DetailedRenewalWrapper(lic, contactName, licenseToOppMap.get(lic.Id), caseExists);
                
                if (wrapper.daysLeft <= 10) {
                    criticalCount++;
                } else if (wrapper.daysLeft <= 30) {
                    upcomingCount++;
                }
                
                data.renewals.add(wrapper);
                totalCount++;
            }
            
            data.stats.add(new StatWrapper('Critical', String.valueOf(criticalCount), 'utility:error', 'stat-icon-box-detail red-bg'));
            data.stats.add(new StatWrapper('Upcoming', String.valueOf(upcomingCount), 'utility:event', 'stat-icon-box-detail orange-bg'));
            data.stats.add(new StatWrapper('Total', String.valueOf(totalCount), 'utility:database', 'stat-icon-box-detail blue-bg'));
            
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        
        return data;
    }

    /**
     * Result wrapper returned by createRenewalOpportunity().
     */
    public class OpportunityResult {
        @AuraEnabled public Boolean success      {get;set;}
        @AuraEnabled public String  opportunityId {get;set;}
        @AuraEnabled public String  message       {get;set;}

        public OpportunityResult(Boolean success, String oppId, String message) {
            this.success       = success;
            this.opportunityId = oppId;
            this.message       = message;
        }
    }

    public class OpportunityCaseResult {
        @AuraEnabled public Boolean success {get;set;}
        @AuraEnabled public String opportunityId {get;set;}
        @AuraEnabled public String caseId {get;set;}
        @AuraEnabled public String message {get;set;}
        @AuraEnabled public Boolean isNewOpportunity {get;set;}

        public OpportunityCaseResult(Boolean success, String oppId, String caseId, String message) {
            this.success = success;
            this.opportunityId = oppId;
            this.caseId = caseId;
            this.message = message;
            this.isNewOpportunity = false;
        }

        public OpportunityCaseResult(Boolean success, String oppId, String caseId, String message, Boolean isNewOpp) {
            this.success = success;
            this.opportunityId = oppId;
            this.caseId = caseId;
            this.message = message;
            this.isNewOpportunity = isNewOpp;
        }
    }


    /**
     * Creates a Renewal Opportunity for the given License__c Id under its partner Account.
     * If an Opportunity already exists for this license (Type = 'Existing Business', not Closed Lost),
     * the existing Opportunity Id is returned without creating a duplicate.
     *
     * Called by the dashboardRenewals LWC modal "Initiate Renewal Process" button.
     */
    @AuraEnabled
    public static OpportunityResult createRenewalOpportunity(Id licenseId) {
        try {
            if (licenseId == null) {
                return new OpportunityResult(false, null, 'License Id is required.');
            }

            // ── Load the license ────────────────────────────────────────────────
            License__c lic = [
                SELECT Id, Name, DateExpires__c, Renewal_Opportunity_Window__c,
                       Server__r.Account__c,
                       Server__r.Account__r.Name,
                       Server__r.Account__r.ParentId,
                       Server__r.Account__r.Parent.Name
                FROM License__c
                WHERE Id = :licenseId
                LIMIT 1
            ];

            // ── Check for existing Renewal Opportunity ───────────────────────────
            List<Opportunity> existing = [
                SELECT Id FROM Opportunity
                WHERE License__c = :licenseId
                  AND Type = 'Existing Business'
                  AND StageName != 'Closed Lost'
                LIMIT 1
            ];
            if (!existing.isEmpty()) {
                return new OpportunityResult(true, existing[0].Id,
                    'A Renewal Opportunity already exists for this license.');
            }

            // ── Determine partner Account ────────────────────────────────────────
            Id partnerAccountId;
            String partnerAccountName;
            if (lic.Server__r != null && lic.Server__r.Account__r != null) {
                if (lic.Server__r.Account__r.ParentId != null) {
                    partnerAccountId   = lic.Server__r.Account__r.ParentId;
                    partnerAccountName = (lic.Server__r.Account__r.Parent != null)
                        ? lic.Server__r.Account__r.Parent.Name : 'Partner';
                } else {
                    partnerAccountId   = lic.Server__r.Account__c;
                    partnerAccountName = lic.Server__r.Account__r.Name;
                }
            }

            if (partnerAccountId == null) {
                return new OpportunityResult(false, null,
                    'Could not determine the partner Account for this license.');
            }

            // ── Build and insert the Opportunity ────────────────────────────────
            Integer windowMonths = (lic.Renewal_Opportunity_Window__c != null)
                ? Integer.valueOf(lic.Renewal_Opportunity_Window__c)
                : ASCRenewalOpportunityBatch.DEFAULT_WINDOW_MONTHS;

            Date expiryDate  = (lic.DateExpires__c != null) ? lic.DateExpires__c.date() : Date.today().addMonths(1);
            String expiryStr = expiryDate.format();

            Opportunity opp = new Opportunity(
                Name                   = 'ASC Renewal - ' + lic.Name + ' - ' + expiryStr,
                AccountId              = partnerAccountId,
                Type                   = 'Existing Business',
                StageName              = 'Prospect',
                CloseDate              = expiryDate,
                Opportunity_tagging__c = 'Enterprise',
                Description            = 'Renewal opportunity initiated from Partner Portal for ASC License '
                                       + lic.Name + '. Expires: ' + expiryStr
                                       + '. Window: ' + windowMonths + ' month(s). Partner: ' + partnerAccountName + '.',
                License__c             = lic.Id
            );
            insert opp;

            return new OpportunityResult(true, opp.Id,
                'Renewal Opportunity created successfully.');

        } catch (Exception e) {
            System.debug('createRenewalOpportunity error: ' + e.getMessage());
            return new OpportunityResult(false, null, e.getMessage());
        }
    }

    /**
     * Creates a Case record for the clicked license using the existing Renewal Opportunity.
     * The Opportunity is expected to already exist for the license. The case description
     * includes the License Id, Opportunity Id and Opportunity Title.
     */
    @AuraEnabled
    public static OpportunityCaseResult createRenewalOpportunityAndCase(Id licenseId) {
        try {
            if (licenseId == null) {
                return new OpportunityCaseResult(false, null, null, 'License Id is required.');
            }

            List<Opportunity> existingOpps = [
                SELECT Id, Name, AccountId
                FROM Opportunity
                WHERE License__c = :licenseId
                  AND Type = 'Existing Business'
                  AND StageName != 'Closed Lost'
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            Boolean isNewOpp = false;
            if (existingOpps.isEmpty()) {
                isNewOpp = true;
                // ── Auto-create the Renewal Opportunity before creating the Case ──
                OpportunityResult oppResult = createRenewalOpportunity(licenseId);
                if (!oppResult.success) {
                    return new OpportunityCaseResult(false, null, null,
                        'Could not create Renewal Opportunity: ' + oppResult.message);
                }
                existingOpps = [
                    SELECT Id, Name, AccountId
                    FROM Opportunity
                    WHERE Id = :oppResult.opportunityId
                    LIMIT 1
                ];
            }

            Opportunity opp = existingOpps[0];

            License__c lic = [
                SELECT Id, Name, DateExpires__c, Server__r.Name, Server__r.Account__c,
                       Server__r.Account__r.Name, Server__r.Account__r.ParentId,
                       Server__r.Account__r.Parent.Name
                FROM License__c
                WHERE Id = :licenseId
                LIMIT 1
            ];

            Id partnerAccountId = null;
            if (lic.Server__r != null && lic.Server__r.Account__r != null) {
                if (lic.Server__r.Account__r.ParentId != null) {
                    partnerAccountId = lic.Server__r.Account__r.ParentId;
                } else {
                    partnerAccountId = lic.Server__r.Account__c;
                }
            }

            Case c = new Case();
            c.Subject = 'Renewal Case - ' + (lic != null ? lic.Name : 'License');
            if (partnerAccountId != null) {
                c.AccountId = partnerAccountId;
            }

            String caseDescription = 'Auto-generated renewal case for License: ' + (lic != null ? lic.Name : String.valueOf(licenseId)) + '\n'
                        + 'License Id: ' + String.valueOf(licenseId) + '\n'
                        + 'Opportunity Id: ' + opp.Id + '\n'
                        + 'Opportunity Title: ' + opp.Name + '\n';

            if (lic != null) {
                String expiryString = (lic.DateExpires__c != null) ? String.valueOf(lic.DateExpires__c) : 'N/A';
                String serverName = (lic.Server__r != null && lic.Server__r.Name != null) ? lic.Server__r.Name : 'N/A';
                String customerName = (lic.Server__r != null && lic.Server__r.Account__r != null && lic.Server__r.Account__r.Name != null)
                    ? lic.Server__r.Account__r.Name
                    : 'N/A';
                caseDescription += 'Expiry Date: ' + expiryString + '\n'
                     + 'Server: ' + serverName + '\n'
                     + 'Customer: ' + customerName + '\n';
            }

            c.Description = caseDescription;
            insert c;

            return new OpportunityCaseResult(true, opp.Id, c.Id, 'Case created successfully using the existing Opportunity.', isNewOpp);

        } catch (Exception e) {
            System.debug('createRenewalOpportunityAndCase error: ' + e.getMessage());
            return new OpportunityCaseResult(false, null, null, e.getMessage());
        }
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

    public class LicenseHistoryWrapper {
        @AuraEnabled public String id {get;set;}
        @AuraEnabled public String name {get;set;}
        @AuraEnabled public String licenseType {get;set;}
        @AuraEnabled public String serverName {get;set;}
        @AuraEnabled public String serverId {get;set;}
        @AuraEnabled public Integer deviceCount {get;set;}
        @AuraEnabled public Integer volume {get;set;}
        @AuraEnabled public String activatedDate {get;set;}
        @AuraEnabled public String expiryDate {get;set;}
        @AuraEnabled public Integer daysRemaining {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public Boolean autoRenewalEnabled {get;set;}
        
        public LicenseHistoryWrapper(License__c lic) {
            this.id = lic.Id;
            this.name = lic.Name;
            this.licenseType = lic.LicenseTypeName__c != null ? lic.LicenseTypeName__c : 'Unknown Product';
            this.serverName = lic.Server__r != null ? lic.Server__r.Name : 'Unassigned';
            this.serverId = lic.Server__r != null && lic.Server__r.ServerId__c != null ? String.valueOf(lic.Server__r.ServerId__c) : 'N/A';
            this.deviceCount = lic.Server__r != null && lic.Server__r.DeviceCount__c != null ? Integer.valueOf(lic.Server__r.DeviceCount__c) : 0;
            this.volume = lic.Volume__c != null ? Integer.valueOf(lic.Volume__c) : 0;
            this.activatedDate = lic.CreatedDate != null ? lic.CreatedDate.format('yyyy-MM-dd') : '';
            this.expiryDate = lic.DateExpires__c != null ? lic.DateExpires__c.format('yyyy-MM-dd') : '';
            
            if (lic.DateExpires__c != null) {
                Date today = Date.today();
                Date expDate = lic.DateExpires__c.date();
                this.daysRemaining = today.daysBetween(expDate);
            } else {
                this.daysRemaining = 0;
            }
            
            if (lic.DateExpires__c == null) {
                this.status = 'Expired';
            } else if (lic.DateExpires__c < DateTime.now()) {
                this.status = 'Expired';
                this.daysRemaining = 0;
            } else if (this.daysRemaining <= 30) {
                this.status = 'Expiring';
            } else {
                this.status = 'Active';
            }
            this.autoRenewalEnabled = (this.status == 'Active');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<LicenseHistoryWrapper> getLicenseHistory() {
        List<LicenseHistoryWrapper> results = new List<LicenseHistoryWrapper>();
        try {
            Id accountId = getLoggedInUserAccountId();
            List<License__c> licenses;
            if (accountId != null) {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Volume__c, LicenseTypeName__c,
                           Server__c, Server__r.Name, Server__r.ServerId__c, Server__r.DeviceCount__c,
                           CreatedDate
                    FROM License__c
                    WHERE Server__c != null AND Server__r.Account__c = :accountId
                    ORDER BY DateExpires__c ASC
                    LIMIT 100
                ];
            } else {
                licenses = [
                    SELECT Id, Name, DateExpires__c, Is_Featured__c, Volume__c, LicenseTypeName__c,
                           Server__c, Server__r.Name, Server__r.ServerId__c, Server__r.DeviceCount__c,
                           CreatedDate
                    FROM License__c
                    WHERE Server__c != null
                    ORDER BY DateExpires__c ASC
                    LIMIT 100
                ];
            }
            for (License__c lic : licenses) {
                results.add(new LicenseHistoryWrapper(lic));
            }
        } catch (Exception e) {
            System.debug('Error in getLicenseHistory: ' + e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
        return results;
    }
}