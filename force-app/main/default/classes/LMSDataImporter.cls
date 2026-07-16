public without sharing class LMSDataImporter {

    public class FeatureDetail {
        public String featureName;
    }

    public class LicenseDetail {
        public Integer moduleId;
        public String moduleName;
        public Integer licenseTypeId;
        public String licenseTypeName;
        public DateTime dateExpires_UTC;
        public DateTime dateExpires_IST;
        public Integer limitUsageDays;
        public String licenseKey;
        public Integer volume;
        public DateTime updatedOn_UTC;
        public DateTime updatedOn_IST;
        public String soNumber;
        public String soLineItemNumber;
        public List<FeatureDetail> additionalFeatures;
    }

    public class ServerDetail {
        public Integer LMS_ServerId;
        public String SF_ServerId;
        public String name;
        public Integer serverEnvironment;
        public Integer operatingSystem;
        public String machineKey;
        public String version;
        public DateTime installationDate;
        public Integer deviceCount;
        public Boolean isActive;
        public DateTime inActiveDate_UTC;
        public DateTime inActiveDate_IST;
        public DateTime updatedOn_UTC;
        public DateTime updatedOn_IST;
        public List<String> partners;
        public List<LicenseDetail> licenses;
    }

    public class ContactDetail {
        public Integer LMS_ContactId;
        public String SF_ContactId;
        public String firstName;
        public String middleName;
        public String lastName;
        public String email;
        public String position;
        public String mobileNo;
        public String phoneExtensionNo;
    }

    public class CustomizationDetail {
        public String soNumber;
        public DateTime releaseDate_UTC;
        public DateTime releaseDate_IST;
        public String description;
    }

    public class EndUser {
        public Integer LMS_EndUserId;
        public String SF_EndUserId;
        public String name;
        public String aliasName;
        public Boolean customization;
        public String city;
        public String country;
        public String territory;
        public Integer userCount;
        public DateTime updatedOn_UTC;
        public DateTime updatedOn_IST;
        public Boolean isActive;
        public List<CustomizationDetail> customizations;
        public List<String> partners;
        public List<ContactDetail> contacts;
        public List<ServerDetail> servers;
    }

    public class ErrorDetail {
        public String code;
        public String message;
    }

    public class PaginationDetail {
        public Integer totalCount;
        public Integer pageSize;
        public Integer page;
    }

    public class LMSResponse {
        public Boolean success;
        public Integer statusCode;
        public List<EndUser> data;
        public List<ErrorDetail> errors;
        public PaginationDetail pagination;
    }

    @AuraEnabled
    public static List<Id> importLMSData(String jsonString) {
        if (String.isBlank(jsonString)) {
            throw new AuraHandledException('JSON input cannot be blank.');
        }

        try {
            LMSResponse response = (LMSResponse) JSON.deserialize(jsonString, LMSResponse.class);
            List<Id> importedAccountIds = new List<Id>();

            if (response.data != null) {
                // 1. Pre-query Accounts by LMS_EndUserId and SF_EndUserId
                Set<String> endUserIds = new Set<String>();
                Set<Id> sfEndUserIds = new Set<Id>();
                for (EndUser eu : response.data) {
                    if (eu.LMS_EndUserId != null) {
                        endUserIds.add(String.valueOf(eu.LMS_EndUserId));
                    }
                    if (String.isNotBlank(eu.SF_EndUserId)) {
                        try {
                            sfEndUserIds.add(Id.valueOf(eu.SF_EndUserId));
                        } catch (Exception e) {}
                    }
                }

                Map<String, Account> existingAccountsByLmsId = new Map<String, Account>();
                Map<Id, Account> existingAccountsBySfId = new Map<Id, Account>();
                
                for (Account acc : [SELECT Id, LMS_End_User_Id__c FROM Account WHERE LMS_End_User_Id__c IN :endUserIds OR Id IN :sfEndUserIds]) {
                    if (String.isNotBlank(acc.LMS_End_User_Id__c)) {
                        existingAccountsByLmsId.put(acc.LMS_End_User_Id__c, acc);
                    }
                    existingAccountsBySfId.put(acc.Id, acc);
                }

                // Process Accounts
                List<Account> accountsToInsert = new List<Account>();
                List<Account> accountsToUpdate = new List<Account>();

                for (EndUser eu : response.data) {
                    Account acc = mapAccount(eu);
                    Account matchedAcc = null;
                    if (String.isNotBlank(eu.SF_EndUserId) && existingAccountsBySfId.containsKey(Id.valueOf(eu.SF_EndUserId))) {
                        matchedAcc = existingAccountsBySfId.get(Id.valueOf(eu.SF_EndUserId));
                    } else if (eu.LMS_EndUserId != null && existingAccountsByLmsId.containsKey(String.valueOf(eu.LMS_EndUserId))) {
                        matchedAcc = existingAccountsByLmsId.get(String.valueOf(eu.LMS_EndUserId));
                    }

                    if (matchedAcc != null) {
                        acc.Id = matchedAcc.Id;
                        accountsToUpdate.add(acc);
                    } else {
                        accountsToInsert.add(acc);
                    }
                }

                if (!accountsToInsert.isEmpty()) {
                    insert accountsToInsert;
                }
                if (!accountsToUpdate.isEmpty()) {
                    update accountsToUpdate;
                }

                // Map LMS_EndUserId to Salesforce Account ID
                Map<String, Id> lmsEndUserIdToAccId = new Map<String, Id>();
                for (Account a : accountsToInsert) {
                    if (String.isNotBlank(a.LMS_End_User_Id__c)) {
                        lmsEndUserIdToAccId.put(a.LMS_End_User_Id__c, a.Id);
                    }
                    importedAccountIds.add(a.Id);
                }
                for (Account a : accountsToUpdate) {
                    if (String.isNotBlank(a.LMS_End_User_Id__c)) {
                        lmsEndUserIdToAccId.put(a.LMS_End_User_Id__c, a.Id);
                    }
                    importedAccountIds.add(a.Id);
                }

                // 2. Pre-query Contacts by LMS_ContactId__c and SF_ContactId
                Set<String> contactLmsIds = new Set<String>();
                Set<Id> sfContactIds = new Set<Id>();
                for (EndUser eu : response.data) {
                    if (eu.contacts != null) {
                        for (ContactDetail cd : eu.contacts) {
                            if (cd.LMS_ContactId != null) {
                                contactLmsIds.add(String.valueOf(cd.LMS_ContactId));
                            }
                            if (String.isNotBlank(cd.SF_ContactId)) {
                                try {
                                    sfContactIds.add(Id.valueOf(cd.SF_ContactId));
                                } catch (Exception e) {}
                            }
                        }
                    }
                }

                Map<String, Contact> existingContactsByLmsId = new Map<String, Contact>();
                Map<Id, Contact> existingContactsBySfId = new Map<Id, Contact>();
                if (!contactLmsIds.isEmpty() || !sfContactIds.isEmpty()) {
                    for (Contact con : [SELECT Id, LMS_ContactId__c FROM Contact WHERE LMS_ContactId__c IN :contactLmsIds OR Id IN :sfContactIds]) {
                        if (String.isNotBlank(con.LMS_ContactId__c)) {
                            existingContactsByLmsId.put(con.LMS_ContactId__c, con);
                        }
                        existingContactsBySfId.put(con.Id, con);
                    }
                }

                // Process Contacts
                List<Contact> contactsToInsert = new List<Contact>();
                List<Contact> contactsToUpdate = new List<Contact>();

                for (EndUser eu : response.data) {
                    Id accountId = lmsEndUserIdToAccId.get(String.valueOf(eu.LMS_EndUserId));
                    if (accountId != null && eu.contacts != null) {
                        for (ContactDetail cd : eu.contacts) {
                            Contact con = mapContact(cd, accountId);
                            Contact matchedCon = null;
                            if (String.isNotBlank(cd.SF_ContactId) && existingContactsBySfId.containsKey(Id.valueOf(cd.SF_ContactId))) {
                                matchedCon = existingContactsBySfId.get(Id.valueOf(cd.SF_ContactId));
                            } else if (cd.LMS_ContactId != null && existingContactsByLmsId.containsKey(String.valueOf(cd.LMS_ContactId))) {
                                matchedCon = existingContactsByLmsId.get(String.valueOf(cd.LMS_ContactId));
                            }

                            if (matchedCon != null) {
                                con.Id = matchedCon.Id;
                                contactsToUpdate.add(con);
                            } else {
                                contactsToInsert.add(con);
                            }
                        }
                    }
                }

                if (!contactsToInsert.isEmpty()) {
                    insert contactsToInsert;
                }
                if (!contactsToUpdate.isEmpty()) {
                    update contactsToUpdate;
                }

                // Process Servers
                for (EndUser eu : response.data) {
                    Id accountId = lmsEndUserIdToAccId.get(String.valueOf(eu.LMS_EndUserId));
                    if (accountId != null && eu.servers != null) {
                        for (ServerDetail sd : eu.servers) {
                            Server__c srv = mapServer(sd, accountId);
                            
                            Server__c existingSrv = findServer(sd);
                            if (existingSrv != null) {
                                srv.Id = existingSrv.Id;
                                update srv;
                            } else {
                                insert srv;
                            }

                            // Process Licenses and Features
                            if (sd.licenses != null) {
                                List<License__c> licensesToUpsert = new List<License__c>();
                                Map<String, List<String>> licenseToFeaturesMap = new Map<String, List<String>>();
                                
                                for (LicenseDetail ld : sd.licenses) {
                                    if (String.isNotBlank(ld.licenseKey)) {
                                        License__c lic = mapLicense(ld, srv.Id);
                                        licensesToUpsert.add(lic);
                                        
                                        if (ld.additionalFeatures != null) {
                                            List<String> features = new List<String>();
                                            for (FeatureDetail fd : ld.additionalFeatures) {
                                                if (String.isNotBlank(fd.featureName)) {
                                                    features.add(fd.featureName);
                                                }
                                            }
                                            licenseToFeaturesMap.put(ld.licenseKey, features);
                                        }
                                    }
                                }

                                if (!licensesToUpsert.isEmpty()) {
                                    Set<String> licKeys = licenseToFeaturesMap.keySet();
                                    Map<String, Id> existingLicMap = new Map<String, Id>();
                                    for (License__c existingLic : [SELECT Id, Name FROM License__c WHERE Name IN :licKeys]) {
                                        existingLicMap.put(existingLic.Name, existingLic.Id);
                                    }

                                    List<License__c> toInsert = new List<License__c>();
                                    List<License__c> toUpdate = new List<License__c>();
                                    for (License__c lic : licensesToUpsert) {
                                        if (existingLicMap.containsKey(lic.Name)) {
                                            lic.Id = existingLicMap.get(lic.Name);
                                            toUpdate.add(lic);
                                        } else {
                                            toInsert.add(lic);
                                        }
                                    }

                                    if (!toUpdate.isEmpty()) {
                                        update toUpdate;
                                    }
                                    if (!toInsert.isEmpty()) {
                                        insert toInsert;
                                    }

                                    List<License__c> allProcessedLicenses = new List<License__c>();
                                    allProcessedLicenses.addAll(toUpdate);
                                    allProcessedLicenses.addAll(toInsert);

                                    Set<Id> allLicenseIds = new Set<Id>();
                                    for (License__c lic : allProcessedLicenses) {
                                        allLicenseIds.add(lic.Id);
                                    }

                                    if (!allLicenseIds.isEmpty()) {
                                        delete [SELECT Id FROM License_Feature__c WHERE License__c IN :allLicenseIds];
                                    }

                                    List<License_Feature__c> featuresToInsert = new List<License_Feature__c>();
                                    for (License__c lic : allProcessedLicenses) {
                                        if (licenseToFeaturesMap.containsKey(lic.Name)) {
                                            for (String featName : licenseToFeaturesMap.get(lic.Name)) {
                                                featuresToInsert.add(new License_Feature__c(
                                                    License__c = lic.Id,
                                                    FeatureName__c = featName
                                                ));
                                            }
                                        }
                                    }

                                    if (!featuresToInsert.isEmpty()) {
                                        insert featuresToInsert;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            return importedAccountIds;
        } catch (Exception e) {
            throw new AuraHandledException('Error importing LMS data: ' + e.getMessage());
        }
    }

    private static Account mapAccount(EndUser eu) {
        Account acc = new Account();
        if (String.isNotBlank(eu.SF_EndUserId)) {
            try {
                Id sfId = Id.valueOf(eu.SF_EndUserId);
                acc.Id = sfId;
            } catch (Exception e) {
                // Ignore if not a valid ID
            }
        }
        acc.Name = eu.name;
        acc.aliasName__c = eu.aliasName;
        acc.LMS_Customization__c = eu.customization;
        acc.BillingCity = eu.city;
        acc.BillingCountry = eu.country;
        acc.Region__c = eu.territory;
        acc.LMS_User_Count__c = eu.userCount;
        acc.LMS_End_User_Id__c = String.valueOf(eu.LMS_EndUserId);
        return acc;
    }

    private static Contact mapContact(ContactDetail cd, Id accountId) {
        Contact con = new Contact();
        if (String.isNotBlank(cd.SF_ContactId)) {
            try {
                Id sfId = Id.valueOf(cd.SF_ContactId);
                con.Id = sfId;
            } catch (Exception e) {
                // Ignore if not a valid ID
            }
        }
        con.AccountId = accountId;
        con.LMS_ContactId__c = String.valueOf(cd.LMS_ContactId);
        con.FirstName = cd.firstName;
        con.MiddleName__c = cd.middleName;
        con.LastName = String.isNotBlank(cd.lastName) ? cd.lastName : 'Unknown';
        con.Email = cd.email;
        con.Title = cd.position;
        con.MobilePhone = cd.mobileNo;
        con.Phone = cd.phoneExtensionNo;
        return con;
    }

    private static Server__c mapServer(ServerDetail sd, Id accountId) {
        Server__c srv = new Server__c();
        srv.Account__c = accountId;
        srv.Name = sd.name;
        srv.ServerId__c = sd.LMS_ServerId;
        srv.SF_ServerId__c = sd.SF_ServerId;
        srv.ServerEnvironment__c = sd.serverEnvironment != null ? String.valueOf(sd.serverEnvironment) : null;
        srv.OperatingSystem__c = sd.operatingSystem != null ? String.valueOf(sd.operatingSystem) : null;
        srv.MachineKey__c = sd.machineKey;
        srv.IsActive__c = sd.isActive;
        return srv;
    }

    private static Server__c findServer(ServerDetail sd) {
        if (String.isNotBlank(sd.SF_ServerId)) {
            try {
                Id sfId = Id.valueOf(sd.SF_ServerId);
                List<Server__c> results = [SELECT Id FROM Server__c WHERE Id = :sfId LIMIT 1];
                if (!results.isEmpty()) return results[0];
            } catch (Exception e) {
                // Ignore
            }
        }
        if (sd.LMS_ServerId != null && sd.LMS_ServerId != 0) {
            List<Server__c> results = [SELECT Id FROM Server__c WHERE ServerId__c = :sd.LMS_ServerId LIMIT 1];
            if (!results.isEmpty()) return results[0];
        }
        return null;
    }

    private static License__c mapLicense(LicenseDetail ld, Id serverId) {
        License__c lic = new License__c();
        lic.Server__c = serverId;
        lic.Name = ld.licenseKey;
        lic.DateExpires__c = ld.dateExpires_UTC != null ? ld.dateExpires_UTC : ld.dateExpires_IST;
        return lic;
    }
}