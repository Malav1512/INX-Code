@RestResource(urlMapping='/lms/enduser')
global with sharing class LMSAccountAPI {

    // ══════════════════════════════════════════════════════════════════
    // Request wrapper classes
    // ══════════════════════════════════════════════════════════════════

    global class ContactRequest {
        global Integer LMS_ContactId;
        global String  SF_ContactId;
        global String  firstName;
        global String  middleName;
        global String  lastName;
        global String  email;
        global String  position;
        global String  mobileNo;
        global String  phoneExtensionNo;
    }

    global class LicenseRequest {
        global Integer licenseDetailId;
        global Integer moduleId;
        global String  moduleName;
        global Integer licenseTypeId;
        global String  licenseTypeName;
        global String  dateExpires_UTC;
        global String  dateExpires_IST;
        global Integer limitUsageDays;
        global String  licenseKey;
        global Integer volume;
        global String  updatedOn_UTC;
        global String  updatedOn_IST;
        global String  soNumber;
        global String  soLineItemNumber;
        global List<Map<String, String>> additionalFeatures;
    }

    global class ServerRequest {
        global Integer LMS_ServerId;
        global String  SF_ServerId;
        global String  name;
        global Integer serverEnvironment;
        global Integer operatingSystem; 
        global String  machineKey;
        global String  version;
        global String  installationDate;
        global Integer deviceCount;
        global Boolean isActive;
        global String  inActiveDate_UTC;
        global String  inActiveDate_IST;
        global String  updatedOn_UTC;
        global String  updatedOn_IST;
        global List<String>        partners;
        global List<LicenseRequest> licenses;
    }

    global class CustomizationRequest {
        global String SONumber;
        global String ReleaseDate_UTC;
        global String ReleaseDate_IST;
        global String Description;
    }

    global class EndUserRequest {
        global String  LMS_EndUserId; 
        global String  SF_EndUserId;
        global String  name;
        global String  aliasName;
        global Boolean customization;
        global String  city;
        global String  country;
        global String  territory;
        global Integer userCount;
        global String  updatedOn_UTC;
        global String  updatedOn_IST;
        global Boolean isActive;
        global List<CustomizationRequest> customizations;
        global List<String>              partners; 
        global List<ContactRequest>        contacts;
        global List<ServerRequest>         servers;
    }

    // ══════════════════════════════════════════════════════════════════
    // Response wrapper classes
    // ══════════════════════════════════════════════════════════════════

    global class ContactResult {
        global Integer LMS_ContactId;
        global String  SF_ContactId;
        global ContactResult(Integer lmsId, String sfId) {
            this.LMS_ContactId = lmsId;
            this.SF_ContactId  = sfId;
        }
    }

    global class ServerResult {
        global Integer LMS_ServerId;
        global String  SF_ServerId;
        global ServerResult(Integer lmsId, String sfId) {
            this.LMS_ServerId = lmsId;
            this.SF_ServerId  = sfId;
        }
    }

    global class ResponseData {
        global String              LMS_EndUserId;
        global String              SF_EndUserId; 
        global List<ContactResult> contacts;
        global List<ServerResult>  servers;
    }

    global class ApiResponse {
        global Boolean      success;
        global Integer      statusCode;
        global ResponseData data;
        global String       errorMessage;
    }

    // ══════════════════════════════════════════════════════════════════
    // POST handler
    // ══════════════════════════════════════════════════════════════════

    @HttpPost
    global static void doPost() {
        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        ApiResponse apiResp   = new ApiResponse();
        String      reqBody   = req.requestBody != null ? req.requestBody.toString() : '';

        // Create transaction Savepoint
        Savepoint sp = Database.setSavepoint();

        try {
            // Set the recursion bypass guard
            LMSEndUserHandler.isSyncing = true;

            // ── 1. Parse payload ──────────────────────────────────────
            EndUserRequest payload = (EndUserRequest) JSON.deserialize(reqBody, EndUserRequest.class);

            if (payload == null || payload.LMS_EndUserId == null) {
                throw new LMSException('LMS_EndUserId is required.');
            }

            String lmsEndUserIdStr = payload.LMS_EndUserId;

            // ── 2. Direct Target Account Upsert Logic ───────────────────
            Account acc = processAccountUpsert(payload);

            ResponseData rd = new ResponseData();
            rd.LMS_EndUserId = lmsEndUserIdStr;

            // ── 3. Insert Customizations ──────────────────────────────
            insertCustomizations(payload.customizations, acc.Id);

            // ── 4. Process Account Partner Relationships ───────────────
            upsertPartners(payload.partners, acc.Id, lmsEndUserIdStr);

            // ── 5. Upsert Contacts ────────────────────────────────────
            List<ContactResult> contactResults = upsertContacts(payload.contacts, acc.Id, lmsEndUserIdStr);

            // ── 6. Upsert Servers + Licenses ──────────────────────────
            List<ServerResult> serverResults = upsertServers(payload.servers, acc.Id);

            rd.SF_EndUserId  = acc.Id;
            rd.contacts      = contactResults;
            rd.servers       = serverResults;
            apiResp.success    = true;
            apiResp.statusCode = 200;
            apiResp.data       = rd;
            res.statusCode     = 200;
            createPayload(reqBody, 'SUCCESS', 'LMSAccount', null);
        } catch (LMSException le) {
            Database.rollback(sp); // Roll back entire transaction
            apiResp.success      = false;
            apiResp.statusCode   = 400;
            apiResp.errorMessage = le.getMessage();
            res.statusCode       = 400;
            createPayload(reqBody, 'ERROR', 'LMSAccount', le.getMessage());
        } catch (Exception e) {
            Database.rollback(sp); // Roll back entire transaction
            apiResp.success      = false;
            apiResp.statusCode   = 500;
            apiResp.errorMessage = e.getMessage();
            res.statusCode       = 500;
            createPayload(reqBody, 'ERROR', 'LMSAccount', e.getMessage());
        } finally {
            // Always reset the bypass guard
            LMSEndUserHandler.isSyncing = false;
        }

        res.responseBody = Blob.valueOf(JSON.serialize(apiResp));
    }

    // ══════════════════════════════════════════════════════════════════
    // Helper Methods for Conditions
    // ══════════════════════════════════════════════════════════════════

    private static Account processAccountUpsert(EndUserRequest p) {
        Account acc = new Account();
        acc.LMS_End_User_Id__c  = p.LMS_EndUserId;
        acc.Name                 = p.name;
        acc.aliasName__c         = p.aliasName;
        acc.BillingCity          = p.city;
        acc.BillingCountry       = p.country;
        acc.region__c            = parseRegion(p.territory);
        acc.LMS_User_Count__c    = p.userCount;
        acc.IsActive__c          = (p.isActive != null) ? p.isActive : true;
        acc.LMS_Customization__c = p.customization;
        acc.LMS_Status__c        = 'Approved';

        // Fetch existing Account matching LMS_EndUserId to determine if we update
        List<Account> existingAccounts = [SELECT Id FROM Account WHERE LMS_End_User_Id__c = :p.LMS_EndUserId LIMIT 1];
        
        if (!existingAccounts.isEmpty()) {
            acc.Id = existingAccounts[0].Id;
        } else if (String.isNotBlank(p.SF_EndUserId)) {
            // Verify that the Salesforce Account ID actually exists
            List<Account> sfAccounts = [SELECT Id FROM Account WHERE Id = :p.SF_EndUserId LIMIT 1];
            if (!sfAccounts.isEmpty()) {
                acc.Id = sfAccounts[0].Id;
            }
            /* OLD CODE:
            acc.Id = p.SF_EndUserId;
            */
        }

        // Enforce update-only validation
        if (acc.Id == null) {
            throw new LMSException('LMS End User ID [' + p.LMS_EndUserId + '] not found in Salesforce.');
        }

        try {
            Database.DMLOptions dmlOpt = new Database.DMLOptions();
            dmlOpt.DuplicateRuleHeader.allowSave = true; 
            dmlOpt.optAllOrNone = true;
            
            Database.update(acc, dmlOpt);
            /* OLD CODE:
            if (acc.Id != null) {
                Database.update(acc, dmlOpt);
            } else {
                Database.insert(acc, dmlOpt);
            }
            */
        } catch (Exception e) {
            throw new LMSException('Exception occurred during Account upsert operation: ' + e.getMessage());
        }

        return acc;
    }

    // ══════════════════════════════════════════════════════════════════
    // Child Object Processing Helpers
    // ══════════════════════════════════════════════════════════════════

    private static void upsertPartners(List<String> partnerIds, Id endUserAccountId, String lmsEndUserIdStr) {
        // 1. Conditionally delete only existing partner relationships that are Approvedd
        List<Partner_Enduser_Relationship__c> toDelete = [
            SELECT Id FROM Partner_Enduser_Relationship__c 
            WHERE End_User_Account__c = :endUserAccountId 
            AND LMS_Status__c = 'Approved'
        ];
        if (!toDelete.isEmpty()) {
            try {
                delete toDelete;
            } catch (Exception e) {
                throw new LMSException('Exception occurred during Partner End User Relationship cleanup: ' + e.getMessage());
            }
        }

        if (partnerIds == null || partnerIds.isEmpty()) return;
    
        // 2. Parse and split comma-separated partner Customer Numbers
        Set<String> cleanPartnerIds = new Set<String>();
        for (String pid : partnerIds) {
            if (String.isNotBlank(pid)) {
                for (String subPart : pid.split(',')) {
                    if (String.isNotBlank(subPart)) {
                        cleanPartnerIds.add(subPart.trim().toUpperCase());
                    }
                }
            }
        }

        if (cleanPartnerIds.isEmpty()) return;

        // 3. Query matching partner accounts
        Map<String, Id> partnerIdMap = new Map<String, Id>();
        for (Account partnerAcc : [SELECT Id, Customer_Number__c FROM Account WHERE Customer_Number__c IN :cleanPartnerIds]) {
            if (partnerAcc.Customer_Number__c != null) {
                partnerIdMap.put(partnerAcc.Customer_Number__c.toUpperCase(), partnerAcc.Id);
            }
        }
    
        // 4. Insert new partner relationships with LMS_Status__c = 'Approved'
        List<Partner_Enduser_Relationship__c> relationshipsToInsert = new List<Partner_Enduser_Relationship__c>();
        for (String pid : cleanPartnerIds) {
            if (partnerIdMap.containsKey(pid)) {
                Id partnerAccountId = partnerIdMap.get(pid);
                
                Partner_Enduser_Relationship__c rel = new Partner_Enduser_Relationship__c();
                rel.End_User_Account__c = endUserAccountId;
                rel.Partner_Account__c  = partnerAccountId;
                rel.LMS_Status__c       = 'Approved';
                relationshipsToInsert.add(rel);
            }
        }
    
        if (!relationshipsToInsert.isEmpty()) {
            try {
                insert relationshipsToInsert; // enforce strict all-or-none
            } catch (Exception e) {
                throw new LMSException('Exception occurred during Partner End User Relationship bulk insert: ' + e.getMessage());
            }
        }
    }

    private static void insertCustomizations(List<CustomizationRequest> customizations, Id accountId) {
        // 1. Delete all existing Customizations for this Account first to avoid duplicate accumulation
        List<Customization__c> existingCustoms = [
            SELECT Id FROM Customization__c 
            WHERE End_User_Account__c = :accountId
        ];
        if (!existingCustoms.isEmpty()) {
            try {
                delete existingCustoms;
            } catch (Exception e) {
                throw new LMSException('Exception occurred during Customizations cleanup: ' + e.getMessage());
            }
        }

        if (customizations == null || customizations.isEmpty()) return;

        // 2. Insert incoming customizations
        List<Customization__c> toInsert = new List<Customization__c>();
        for (CustomizationRequest custReq : customizations) {
            Customization__c cust = new Customization__c();
            cust.End_User_Account__c  = accountId;
            cust.SO_Number__c   = custReq.SONumber; 
            cust.Description__c = custReq.Description;
            
            if (String.isNotBlank(custReq.ReleaseDate_IST)) {
                cust.Release_Date_IST__c = Date.valueOf(custReq.ReleaseDate_IST.left(10));
            } 
            if (String.isNotBlank(custReq.ReleaseDate_UTC)) {
                cust.Release_Date_UTC__c  = Date.valueOf(custReq.ReleaseDate_UTC.left(10));
            }
            toInsert.add(cust);
        }

        try {
            insert toInsert; // enforce strict all-or-none
        } catch (Exception e) {
            throw new LMSException('Exception occurred during Customizations bulk insertion: ' + e.getMessage());
        }
    }

    private static List<ContactResult> upsertContacts(List<ContactRequest> contacts, Id accountId, String lmsEndUserIdStr) {
        List<ContactResult> results = new List<ContactResult>();
        if (contacts == null || contacts.isEmpty()) return results;

        // 1. Gather all LMS IDs and SF IDs to query existing records in bulk
        Set<String> lmsIds = new Set<String>();
        Set<Id> sfContactIds = new Set<Id>();
        for (ContactRequest cr : contacts) {
            if (cr.LMS_ContactId != null) {
                lmsIds.add(String.valueOf(cr.LMS_ContactId));
            }
            if (String.isNotBlank(cr.SF_ContactId)) {
                try {
                    sfContactIds.add((Id)cr.SF_ContactId);
                } catch (Exception e) {}
            }
        }

        // 2. Query existing contacts by LMS ID
        Map<String, Contact> existingByLmsId = new Map<String, Contact>();
        if (!lmsIds.isEmpty()) {
            for (Contact c : [SELECT Id, LMS_ContactId__c, AccountId, Account.LMS_End_User_Id__c FROM Contact WHERE LMS_ContactId__c IN :lmsIds]) {
                existingByLmsId.put(c.LMS_ContactId__c, c);
            }
        }

        // 3. Query existing contacts by SF ID
        Map<Id, Contact> existingBySfId = new Map<Id, Contact>();
        if (!sfContactIds.isEmpty()) {
            existingBySfId = new Map<Id, Contact>([SELECT Id, AccountId, Account.LMS_End_User_Id__c FROM Contact WHERE Id IN :sfContactIds]);
        }

        // 4. Build list of contacts and identify duplicate check candidates
        List<Contact> allContacts = new List<Contact>();
        List<Contact> duplicatesToSearch = new List<Contact>();
        List<Integer> indexMapping = new List<Integer>(); // Maps duplicatesToSearch index back to allContacts index

        for (ContactRequest cr : contacts) {
            Contact c = new Contact();
            String lmsId = cr.LMS_ContactId != null ? String.valueOf(cr.LMS_ContactId) : null;
            if (lmsId != null) c.LMS_ContactId__c = lmsId;
            
            c.AccountId               = accountId;
            c.FirstName               = cr.firstName;
            c.LastName                = String.isNotBlank(cr.lastName) ? cr.lastName : 'Unknown';
            c.MiddleName__c           = cr.middleName;
            c.Email                   = cr.email;
            c.MobilePhone             = cr.mobileNo;
            c.Title                   = cr.position;
            c.Phone                   = cr.phoneExtensionNo;

            // Resolve ID securely (verifying AccountId matches)
            Boolean idResolved = false;

            if (String.isNotBlank(cr.SF_ContactId)) {
                try {
                    Id sfId = (Id)cr.SF_ContactId;
                    if (existingBySfId.containsKey(sfId)) {
                        Contact existingCon = existingBySfId.get(sfId);
                        if (existingCon.AccountId == null || (existingCon.Account.LMS_End_User_Id__c != null && existingCon.Account.LMS_End_User_Id__c == lmsEndUserIdStr)) {
                            c.Id = sfId;
                            idResolved = true;
                        }
                    }
                } catch (Exception e) {}
            }
            
            if (!idResolved && lmsId != null && existingByLmsId.containsKey(lmsId)) {
                Contact existingCon = existingByLmsId.get(lmsId);
                if (existingCon.AccountId == null || (existingCon.Account.LMS_End_User_Id__c != null && existingCon.Account.LMS_End_User_Id__c == lmsEndUserIdStr)) {
                    c.Id = existingCon.Id;
                    idResolved = true;
                }
            }

            if (!idResolved) {
                // Add to list for bulkified duplicate checking
                duplicatesToSearch.add(c);
                indexMapping.add(allContacts.size());
            }
            allContacts.add(c);
        }

        // 5. Bulk find duplicates for contacts that still need matching
        if (!duplicatesToSearch.isEmpty()) {
            Datacloud.FindDuplicatesResult[] dupResults = Datacloud.FindDuplicates.findDuplicates(duplicatesToSearch);
            
            // Gather all candidate matched contact IDs
            Set<Id> candidateMatchedIds = new Set<Id>();
            Map<Integer, Id> searchIndexToMatchedId = new Map<Integer, Id>();
            
            for (Integer i = 0; i < dupResults.size(); i++) {
                Id matchedId = getMatchedContactId(dupResults[i]);
                if (matchedId != null) {
                    candidateMatchedIds.add(matchedId);
                    searchIndexToMatchedId.put(i, matchedId);
                }
            }
            
            // Query their Account IDs to ensure we only match if they belong to this Account (or no Account)
            Map<Id, Contact> matchedContactsDetails = new Map<Id, Contact>();
            if (!candidateMatchedIds.isEmpty()) {
                matchedContactsDetails = new Map<Id, Contact>([
                    SELECT Id, AccountId, Account.LMS_End_User_Id__c FROM Contact WHERE Id IN :candidateMatchedIds
                ]);
            }
            
            // Assign matched IDs conditionally
            for (Integer i = 0; i < dupResults.size(); i++) {
                if (searchIndexToMatchedId.containsKey(i)) {
                    Id matchedId = searchIndexToMatchedId.get(i);
                    Contact matchedCon = matchedContactsDetails.get(matchedId);
                    if (matchedCon != null && (matchedCon.AccountId == null || (matchedCon.Account.LMS_End_User_Id__c != null && matchedCon.Account.LMS_End_User_Id__c == lmsEndUserIdStr))) {
                        Integer targetIdx = indexMapping[i];
                        allContacts[targetIdx].Id = matchedId;
                    }
                }
            }
        }

        // 6. Split into Insert and Update lists to allow using DuplicateRuleHeader options
        List<Contact> toInsert = new List<Contact>();
        List<Contact> toUpdate = new List<Contact>();
        for (Contact c : allContacts) {
            if (c.Id != null) {
                toUpdate.add(c);
            } else {
                toInsert.add(c);
            }
        }

        // Configure DML Options to bypass duplicate warnings on insert/update
        Database.DMLOptions dmlOpt = new Database.DMLOptions();
        dmlOpt.DuplicateRuleHeader.allowSave = true;
        dmlOpt.optAllOrNone = true;

        try {
            if (!toInsert.isEmpty()) {
                List<Database.SaveResult> srs = Database.insert(toInsert, dmlOpt);
                for (Database.SaveResult sr : srs) {
                    if (!sr.isSuccess()) throwDmlError('Contact Insert', sr.getErrors());
                }
            }
            if (!toUpdate.isEmpty()) {
                List<Database.SaveResult> srs = Database.update(toUpdate, dmlOpt);
                for (Database.SaveResult sr : srs) {
                    if (!sr.isSuccess()) throwDmlError('Contact Update', sr.getErrors());
                }
            }
        } catch (Exception e) {
            throw new LMSException('Exception occurred during Contacts DML operations: ' + e.getMessage());
        }

        // Re-query mapping for returning results
        Map<String, Id> lmsToSfId = new Map<String, Id>();
        for (Contact c : [SELECT Id, LMS_ContactId__c FROM Contact WHERE LMS_ContactId__c IN :lmsIds]) {
            lmsToSfId.put(c.LMS_ContactId__c, c.Id);
        }

        for (ContactRequest cr : contacts) {
            String key = cr.LMS_ContactId != null ? String.valueOf(cr.LMS_ContactId) : null;
            results.add(new ContactResult(cr.LMS_ContactId, lmsToSfId.get(key)));
        }
        return results;
    }

    private static Id getMatchedContactId(Datacloud.FindDuplicatesResult res) {
        for (Datacloud.DuplicateResult dupRes : res.getDuplicateResults()) {
            for (Datacloud.MatchResult matRes : dupRes.getMatchResults()) {
                for (Datacloud.MatchRecord match : matRes.getMatchRecords()) {
                    Id matchedId = match.getRecord().Id;
                    if (matchedId.getSobjectType() == Contact.SObjectType) {
                        return matchedId;
                    }
                }
            }
        }
        return null;
    }

    private static List<ServerResult> upsertServers(List<ServerRequest> servers, Id accountId) {
        List<ServerResult> results = new List<ServerResult>();
        if (servers == null || servers.isEmpty()) return results;

        Map<Integer, List<LicenseRequest>> serverLicenseMap = new Map<Integer, List<LicenseRequest>>();
        List<Server__c> toUpsert = new List<Server__c>();

        for (ServerRequest sr : servers) {
            Server__c s = new Server__c();
            if (sr.LMS_ServerId != null) s.ServerId__c = sr.LMS_ServerId;
    
            s.Name                  = sr.name;
            s.Account__c            = accountId;
            s.ServerEnvironment__c  = sr.serverEnvironment != null ? String.valueOf(sr.serverEnvironment) : null;
            s.OperatingSystem__c    = sr.operatingSystem != null ? String.valueOf(sr.operatingSystem) : null;
            s.MachineKey__c        = sr.machineKey;
            s.Version__c            = sr.version;
            s.DeviceCount__c        = sr.deviceCount;
            s.IsActive__c           = (sr.isActive != null) ? sr.isActive : true;
            if (String.isNotBlank(sr.installationDate)) {
                s.Installation_Date__c = Date.valueOf(sr.installationDate.left(10));
            }
            if (String.isNotBlank(sr.inActiveDate_UTC)) {
                s.InActiveDate_UST__c = parseDateTime(sr.inActiveDate_UTC);
            }
            if (String.isNotBlank(sr.inActiveDate_IST)) {
                s.inActiveDate_IST__c = parseDateTime(sr.inActiveDate_IST);
            }
            if (String.isNotBlank(sr.SF_ServerId)) s.Id = sr.SF_ServerId;
            toUpsert.add(s);
            
            if (sr.LMS_ServerId != null && sr.licenses != null && !sr.licenses.isEmpty()) {
                if (!serverLicenseMap.containsKey(sr.LMS_ServerId)) {
                    serverLicenseMap.put(sr.LMS_ServerId, new List<LicenseRequest>());
                }
                serverLicenseMap.get(sr.LMS_ServerId).addAll(sr.licenses);
            }
        }
    
        List<Database.UpsertResult> urs;
        try {
            urs = Database.upsert(toUpsert, Server__c.ServerId__c, false);
        } catch (Exception e) {
            throw new LMSException('Exception occurred during Servers bulk upsert: ' + e.getMessage());
        }

        Set<Decimal> lmsServerIds = new Set<Decimal>();
        for (ServerRequest sr : servers) {
            if (sr.LMS_ServerId != null) lmsServerIds.add(sr.LMS_ServerId);
        }

        Map<Integer, Id> lmsToSfServerIdMap = new Map<Integer, Id>();
        for (Server__c s : [SELECT Id, ServerId__c FROM Server__c WHERE ServerId__c IN :lmsServerIds]) {
            lmsToSfServerIdMap.put(s.ServerId__c.intValue(), s.Id);
        }

        Integer idx = 0;
        for (ServerRequest sr : servers) {
            if (!urs[idx].isSuccess()) {
                throwDmlError('Server Matching', urs[idx].getErrors());
            }
            Id sfId = sr.LMS_ServerId != null ? lmsToSfServerIdMap.get(sr.LMS_ServerId) : null;
            results.add(new ServerResult(sr.LMS_ServerId, sfId));
            idx++;
        }

        if (!serverLicenseMap.isEmpty()) {
            upsertLicenses(serverLicenseMap, lmsToSfServerIdMap, accountId);
        }

        return results;
    }

    private static void upsertLicenses(Map<Integer, List<LicenseRequest>> serverLicenseMap, Map<Integer, Id> lmsToSfServerIdMap, Id accountId) {
        // 1. Gather all licenseDetailIds from payload to delete their existing features
        List<String> licenseDetailExternalIds = new List<String>();
        for (Integer lmsServerId : serverLicenseMap.keySet()) {
            for (LicenseRequest lr : serverLicenseMap.get(lmsServerId)) {
                if (lr.licenseDetailId != null) {
                    licenseDetailExternalIds.add(String.valueOf(lr.licenseDetailId));
                }
            }
        }

        // 2. Query and delete all existing Features for these licenses to prevent duplicate/stale records
        if (!licenseDetailExternalIds.isEmpty()) {
            try {
                // Delete child features first to prevent orphans
                delete [SELECT Id FROM License_Feature__c WHERE License__r.License_Detail_ID__c IN :licenseDetailExternalIds];
            } catch (Exception e) {
                throw new LMSException('Exception occurred during Licenses features cleanup: ' + e.getMessage());
            }
        }

        List<License__c> toUpsert = new List<License__c>();
        List<LicenseRequest> requestOrder = new List<LicenseRequest>();

        // 3. Build licenses to upsert
        for (Integer lmsServerId : serverLicenseMap.keySet()) {
            Id sfServerId = lmsToSfServerIdMap.get(lmsServerId);
            if (sfServerId == null) continue; 

            for (LicenseRequest lr : serverLicenseMap.get(lmsServerId)) {
                if (String.isBlank(lr.licenseKey)) continue;

                License__c lic = new License__c();
                lic.Server__c           = sfServerId; 
                lic.End_User_Account__c = accountId; 
                lic.LicenseKey__c       = lr.licenseKey;
                lic.ModuleId__c         = lr.moduleId;
                lic.ModuleName__c       = lr.moduleName;
                lic.LicenseTypeId__c    = lr.licenseTypeId;
                lic.LicenseTypeName__c  = lr.licenseTypeName;
                lic.LimitUsageDays__c   = lr.limitUsageDays;
                lic.Volume__c           = lr.volume;
                lic.SONumber__c         = lr.soNumber;
                lic.SOLineItemNumber__c = lr.soLineItemNumber;
                lic.License_Detail_ID__c = lr.licenseDetailId != null ? String.valueOf(lr.licenseDetailId) : null;

                if (String.isNotBlank(lr.dateExpires_UTC)) {
                    lic.DateExpires__c  = parseDateTime(lr.dateExpires_UTC);
                }
                if (String.isNotBlank(lr.dateExpires_IST)) {
                    lic.dateExpiresIST__c = parseDateTime(lr.dateExpires_IST);
                }
                toUpsert.add(lic);
                requestOrder.add(lr);
            }
        }

        // 4. Bulk Upsert Licenses
        if (!toUpsert.isEmpty()) {
            try {
                List<Database.UpsertResult> urs = Database.upsert(toUpsert, License__c.License_Detail_ID__c, false);
                for (Integer i = 0; i < urs.size(); i++) {
                    if (!urs[i].isSuccess()) {
                        throwDmlError('License Upsert', urs[i].getErrors());
                    }
                }

                // 5. Build and insert new License Features
                List<License_Feature__c> featuresToInsert = new List<License_Feature__c>();
                for (Integer i = 0; i < toUpsert.size(); i++) {
                    Id licId = toUpsert[i].Id;
                    LicenseRequest lr = requestOrder[i];
                    
                    if (lr.additionalFeatures != null && !lr.additionalFeatures.isEmpty()) {
                        for (Map<String, String> featMap : lr.additionalFeatures) {
                            String featName = featMap.get('featureName');
                            if (String.isNotBlank(featName)) {
                                License_Feature__c lf = new License_Feature__c();
                                lf.License__c = licId;
                                lf.FeatureName__c = featName;
                                lf.End_User_Account__c = accountId;
                                featuresToInsert.add(lf);
                            }
                        }
                    }
                }

                if (!featuresToInsert.isEmpty()) {
                    insert featuresToInsert;
                }

            } catch (Exception e) {
                throw new LMSException('Exception occurred during Licenses bulk upsertion: ' + e.getMessage());
            }
        }
    }

    // ══════════════════════════════════════════════════════════════════
    // Utilities
    // ══════════════════════════════════════════════════════════════════

    private static DateTime parseDateTime(String isoStr) {
        try {
            return (DateTime) JSON.deserialize('"' + isoStr + '"', DateTime.class);
        } catch (Exception e) { return null; }
    }

    private static String parseRegion(String raw) {
        if (String.isBlank(raw)) return null;
        
        String t = raw.trim();
        if (t.equalsIgnoreCase('NORTH AMERICA') || t.equalsIgnoreCase('NORTH_AMERICA')) {
            return 'North_America';
        }
        
        return raw;
    }

    private static void throwDmlError(String ctx, List<Database.Error> errors) {
        List<String> msgs = new List<String>();
        for (Database.Error e : errors) msgs.add(e.getStatusCode() + ': ' + e.getMessage());
        throw new LMSException('DML error on ' + ctx + ' – ' + String.join(msgs, ' | '));
    }

    private static void createPayload(String body, String status, String objectType, String jsonExec) {
        try {
            Payload_Object__c po = new Payload_Object__c();
            po.JSON__c = body;
            po.start_date__c = Date.today();
            po.Status__c  = status;
            po.Object_Type__c = objectType;
            po.JSONException_Message__c = jsonExec;
            insert po;
        } catch (Exception ex) {
            System.debug(LoggingLevel.ERROR, 'LMSAccountAPI Payload Logging Failed: ' + ex.getMessage());
        }
    }

    @AuraEnabled
    public static String syncAccountFromLMS(Id accountId) {
        String responseBody = '';
        try {
            Account acc = [SELECT Id, LMS_End_User_Id__c, Name FROM Account WHERE Id = :accountId LIMIT 1];
            if (String.isBlank(acc.LMS_End_User_Id__c)) {
                String errorMsg = 'Error: LMS End User ID is missing on this Account.';
                createPayload('AccountId: ' + accountId, 'ERROR', 'LMSAccount', errorMsg);
                return errorMsg;
            }
            
            String accessToken = LMSAuthService.getAccessToken();
            
            HttpRequest req = new HttpRequest();
            // Use query parameters for LMS_EndUserId, pageSize, and page
            String endpoint = Label.LMS_URL + '/api/v1/endusers?LMS_EndUserId=' + EncodingUtil.urlEncode(acc.LMS_End_User_Id__c, 'UTF-8') + '&pageSize=1&page=1';
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(15000);
            
            HttpResponse res = new Http().send(req);
            responseBody = res.getBody();
            Integer statusCode = res.getStatusCode();
            
            Map<String, Object> jsonMap;
            Object matchedEndUserObj = null;
            
            if (statusCode == 200) {
                jsonMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (jsonMap.containsKey('success') && (Boolean)jsonMap.get('success')) {
                    Object data = jsonMap.get('data');
                    if (data instanceof Map<String, Object>) {
                        matchedEndUserObj = data;
                    } else if (data instanceof List<Object>) {
                        List<Object> listData = (List<Object>) data;
                        if (!listData.isEmpty()) {
                            matchedEndUserObj = listData[0];
                        }
                    }
                }
            }
            
            if (matchedEndUserObj == null) {
                String errorMsg = 'Error: Could not find matching End User in LMS (Status Code: ' + statusCode + ').';
                createPayload(responseBody, 'ERROR', 'LMSAccount', errorMsg);
                return errorMsg;
            }
            
            // Serialize matched object and deserialize it into our EndUserRequest structure
            Map<String, Object> euMap = (Map<String, Object>) matchedEndUserObj;
            if (euMap.containsKey('LMS_EndUserId')) {
                Object lmsIdObj = euMap.get('LMS_EndUserId');
                if (lmsIdObj != null) {
                    euMap.put('LMS_EndUserId', String.valueOf(lmsIdObj));
                }
            }
            
            String endUserJson = JSON.serialize(euMap);
            EndUserRequest payload = (EndUserRequest) JSON.deserialize(endUserJson, EndUserRequest.class);
            
            // Create transaction Savepoint after callouts, right before starting DML
            Savepoint sp = Database.setSavepoint();
            try {
                // Set the recursion bypass guard
                LMSEndUserHandler.isSyncing = true;

                Account updatedAcc = processAccountUpsert(payload);
                insertCustomizations(payload.customizations, updatedAcc.Id);
                upsertPartners(payload.partners, updatedAcc.Id, payload.LMS_EndUserId);
                upsertContacts(payload.contacts, updatedAcc.Id, payload.LMS_EndUserId);
                upsertServers(payload.servers, updatedAcc.Id);
            } catch (Exception e) {
                Database.rollback(sp); // Roll back DML if anything fails
                throw e; // Rethrow to log error and return
            } finally {
                // Always reset the bypass guard
                LMSEndUserHandler.isSyncing = false;
            }
            
            createPayload(responseBody, 'SUCCESS', 'LMSAccount', null);
            return 'Success: Account and all related LMS data synced successfully.';
        } catch (Exception e) {
            createPayload(responseBody, 'ERROR', 'LMSAccount', e.getMessage());
            return 'Error: ' + e.getMessage();
        }
    }

    global class LMSException extends Exception {}
}