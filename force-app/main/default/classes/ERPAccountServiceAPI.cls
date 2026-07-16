/**
 * @description  REST endpoint — receives ERP Account payload and upserts
 *               Salesforce Account + nested Contacts.
 *
 * Endpoint  :  POST /services/apexrest/erp/v1/accounts
 * Auth      :  OAuth 2.0 Bearer (ERP Integration Profile)
 *
 * ERP → Salesforce Field Mapping
 * ─────────────────────────────────────────────────────────────────
 *  extCustomerId              → Customer_Number__c      (upsert key)
 *  extCustomerName            → Name
 *  extSiteId                  → ERP_Site_ID__c
 *  extAddressLine1            → BillingStreet
 *  extCity                    → BillingCity
 *  extCountryName             → BillingCountry             (full name, direct)
 *  extCountryCode             → ERP_Country_Code__c        (raw, nullable)
 *  extWebsite                 → Website                    (https:// prefixed if missing)
 *  extSalesRepId              → ERP_Sales_Rep_ID__c
 *  extCurrencyId              → ERP_Currency__c
 *  extInternalCustomer        → ERP_Internal_Customer__c   ("Y"→true / "N"→false)
 *  extTerms                   → ERP_Payment_Terms__c
 *  extActive                  → ERP_Active__c              ("Y"→true / "N"→false)
 *  extDefaultARAcctId         → ERP_Default_AR_Acct__c
 *  extTerritory               → ERP_Territory__c
 *  extMarket                  → ERP_Market__c
 *  extPriority                → ERP_Priority__c            (nullable)
 *  extAccountOpen             → ERP_Account_Open_Date__c   ("YYYY-MM-DD HH:mm:ss")
 *  extAccountModified         → ERP_Account_Modified_Date__c
 *  extWarrantyLength          → ERP_Warranty_Length__c
 *  extBusinessClassification  → ERP_Business_Classification__c
 *  extMouSignDate             → ERP_MOU_Sign_Date__c       ("NA" treated as null)
 *  extCreditLimit             → Credit_Limit__c            (nullable; FLS restricted)
 *  extCreditBalance           → Credit_Balance__c          (FLS restricted)
 *
 * Contact sub-payload mapping
 * ─────────────────────────────────────────────────────────────────
 *  extConId                   → ERP_Contact_ID__c          (upsert key)
 *  extFirstName               → FirstName                  (trimmed)
 *  extMiddleName              → MiddleName                 (nullable)
 *  extLastName                → LastName                   (MANDATORY, trimmed)
 *  extEmailAddress            → Email                      (trimmed)
 *  extPhoneExt                → Phone
 *  extMobilePhone             → MobilePhone                (nullable, trimmed)
 *  extSalutation              → ERP_Salutation__c          (nullable)
 *  extPosition                → Title                      (nullable)
 *
 * @author   Saloni jain
 * @version  1.0
 */
@RestResource(urlMapping='/erp/v1/*')
global with sharing class ERPAccountServiceAPI {

    // ─── DTOs ─────────────────────────────────────────────────────────────────

    /** Mirrors the inbound ERP JSON field names exactly */
    global class AccountPayload {
        public String  extCustomerId;               // MANDATORY — upsert key
        public String  extCustomerName;             // MANDATORY
        public String  extSiteId;
        public String  extAddressLine1;
        public String  extCity;
        public String  extCountryCode;              // nullable (null in sample)
        public String  extWebsite;
        public String  extSalesRepId;
        public String  extCurrencyId;
        public String  extInternalCustomer;         // "Y" / "N"
        public String  extCountryName;
        public String  extTerms;
        public String  extActive;                   // "Y" / "N"
        public String  extDefaultARAcctId;
        public String  extTerritory;
        public String  extMarket;
        public String  extPriority;                 // nullable
        public String  extAccountOpen;              // "YYYY-MM-DD HH:mm:ss"
        public String  extLastAccountModified;          // "YYYY-MM-DD HH:mm:ss"
        public String  extWarrantyLength;
        public String  extBusinessClassification;
        public String  extMouSignDate;              // "NA" or date string
        public String  extCreditLimit;              // nullable numeric string
        public String  extCreditBalance;            // e.g. "4102.480000"
        public String  extCreditStatus;
        public List<ContactPayload> contacts;
    }

    /** Mirrors the nested contacts[] array field names exactly */
    global class ContactPayload {
        public String extConId;                     // ERP Contact ID — upsert key
        public String extFirstName;
        public String extMiddleName;                // nullable
        public String extLastName;                  // MANDATORY
        public String extEmailAddress;              // trimmed
        public String extPhoneExt;
        public String extMobilePhone;               // nullable, trimmed
        public String extSalutation;                // nullable
        public String extPosition;                  // nullable → Title
    }

    /** Standard JSON response envelope */
    global class ApiResponse {
        public Boolean      success;
        public String       message;
        public String       salesforceId;
        public String       errorCode;
        public Integer      httpStatus;
        public List<String> contactResults;

        ApiResponse(Boolean s, String msg, Integer status) {
            this.success    = s;
            this.message    = msg;
            this.httpStatus = status;
        }
    }
    private static final String LOG_OBJ = 'Account';
	
    // ─── Allowed salutation values ────────────────────────────────────────────
    private static final Set<String> ALLOWED_SALUTATIONS =
        new Set<String>{ 'Mr.', 'Mrs.', 'Ms.', 'Dr.', 'Prof.' };
	private static final Map<String, String> CREDIT_STATUS_MAP = new Map<String, String>{
    'A' => 'OK',
    'H' => 'ON HOLD',
    'O' => 'ORDERS ON HOLD',
    'S' => 'SHIPMENTS ON HOLD'
	};



     private static final Set<String> BUSINESS_CLASSIFICATION = 
    new Set<String> {'Integrator','Reseller','Distributor','OEM','Distributer','Other','VAR'};
         
    @HttpPost
    global static void handlePost() {
        RestRequest  req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        ApiResponse apiResp;
        String body;
        String countryName;
		try {
            body = req.requestBody.toString(); // Standard
            if (req.requestBody != null) {
                body = req.requestBody.toString(); 
                // If you suspect the ERP isn't sending standard UTF-8:
                // body = EncodingUtil.urlDecode(req.requestBody.toString(), 'UTF-8'); 
            }
            AccountPayload payload = parsePayload(body);
            if (payload == null) {
                apiResp = buildError('ERR-ACC-001', 400,
                    'Request validation failed — payload is empty or unparseable');
                writeLog(null, null, 'UPSERT', 'ERROR', 'ERR-ACC-001', apiResp.message, false);
                respond(res, 400, apiResp); return;
            }
            // ── Validate mandatory fields — ZERO DML before this point ────────
            String validationError = validatePayload(payload);
            if (validationError != null) {
                apiResp = buildError('ERR-ACC-001', 400, validationError);
                writeLog(null, payload.extCustomerId,
                         'UPSERT', 'ERROR', 'ERR-ACC-001', validationError, false);
                createPayload(body, 'ERROR', 'Account', validationError);
                respond(res, 400, apiResp); return;
            }
            Account existingAccount = findAccountIdByCid(payload.extCustomerId);

                if (existingAccount == null) {
                    // If not found by ID, ask Salesforce's Fuzzy Engine to find the "Duplicate" 
                    // that is causing the "Use one of these records" error.
                    Account candidate = new Account(
                        Name = payload.extCustomerName,
                        BillingStreet = payload.extAddressLine1,
                        BillingCity = payload.extCity,
                        BillingCountry = payload.extCountryName
                    );
                
                    Datacloud.FindDuplicatesResult[] results = Datacloud.FindDuplicates.findDuplicates(new List<Account>{candidate});
                    for (Datacloud.FindDuplicatesResult result : results) {
                        for (Datacloud.DuplicateResult dupRes : result.getDuplicateResults()) {
                            for (Datacloud.MatchResult matRes : dupRes.getMatchResults()) {
                                if (!matRes.getMatchRecords().isEmpty()) {
                                    // Grab the ID of the record Salesforce is flagging as a duplicate
                                    Id matchedId = matRes.getMatchRecords()[0].getRecord().Id;
                                    existingAccount = [SELECT Id, Lock_Account__c FROM Account WHERE Id = :matchedId LIMIT 1];
                                    /* OLD CODE:
                                    existingAccount = new Account(Id = matchedId);
                                    */
                                    break;
                                }
                            }
                        }
                    }
                }
                if (existingAccount == null) {
                    String errMsg = 'CID [' + payload.extCustomerId + '] not found in Salesforce';
                    apiResp = buildError('ERR-ACC-404', 404, errMsg);
                    writeLog(null, payload.extCustomerId, 'UPDATE', 'ERROR', 'ERR-ACC-404', errMsg, false);
                    createPayload(body, 'ERROR', 'Account', errMsg);
                    respond(res, 404, apiResp);
                    return; // STOP EXECUTION: Prevent any DML
                }
            if(existingAccount.Lock_Account__c){
                String errMsg = 'CID [' + payload.extCustomerId + '] is locked to update';
                apiResp = buildError('ERR-ACC-409', 404, errMsg);
                writeLog(null, payload.extCustomerId, 'UPDATE', 'ERROR', 'ERR-ACC-409', errMsg, false);
                createPayload(body, 'ERROR', 'Account', errMsg);
                respond(res, 404, apiResp);
                return; // STOP EXECUTION: Prevent any DML
            }
            // --- 2. STRICT CREDIT STATUS VALIDATION ---
        	if (String.isNotBlank(payload.extCreditStatus)) {
            	String code = payload.extCreditStatus.trim().toUpperCase();
            	if (!CREDIT_STATUS_MAP.containsKey(code)) {
                    String errMsg = 'Invalid Credit Status code: ' + code + '. Expected A, H, O, or S.';
                    apiResp = buildError('ERR-ACC-006', 400, errMsg); // New Error Code
                    writeLog(null, payload.extCustomerId, 'UPSERT', 'ERROR', 'ERR-ACC-006', errMsg, false);
                    createPayload(body, 'ERROR', 'Account', errMsg);
                    respond(res, 400, apiResp); 
                    return; // STOP EXECUTION
                }
            }
            if (String.isNotBlank(payload.extBusinessClassification)) {
            	String code = payload.extBusinessClassification.trim();
            	if (!BUSINESS_CLASSIFICATION.contains(code)) {
                    String errMsg = 'Invalid business classification: ' + code;
                    apiResp = buildError('ERR-ACC-006', 400, errMsg); // New Error Code
                    writeLog(null, payload.extCustomerId, 'UPSERT', 'ERROR', 'ERR-ACC-006', errMsg, false);
                    createPayload(body, 'ERROR', 'Account', errMsg);
                    respond(res, 400, apiResp); 
                    return; // STOP EXECUTION
            }
        }
            
           	countryName = getAvailableCountryName(payload.extCountryCode,payload.extCountryName);
            if(countryName == null){
                String errMsg = 'CountryCode or CountryName is null or invalid';
                apiResp = buildError('ERR-ACC-007', 400, errMsg); // New Error Code
                writeLog(null, payload.extCustomerId, 'UPSERT', 'ERROR', 'ERR-ACC-006', errMsg, false);
                createPayload(body, 'ERROR', 'Account', errMsg);
                respond(res, 400, apiResp); 
                return; // STOP EXECUTION
            }
            Account acc = buildAccount(payload, (existingAccount != null ? existingAccount.Id : null),countryName);

            Database.DMLOptions dml = new Database.DMLOptions();
            dml.DuplicateRuleHeader.allowSave = true; // This tells SF to ignore the "Use one of these records?" alert
            dml.optAllOrNone = false; // This prevents the DmlException from crashing your code
            
            Database.SaveResult sr;
            if (acc.Id != null) {
                sr = Database.update(acc, dml);
            } else {
                sr = Database.insert(acc, dml);
            }
            
            if (!sr.isSuccess()) {
                // If we are STILL getting an error here, it's because the Duplicate Rule 
                // is set to "BLOCK" in Salesforce Setup. 
                String msg = processDmlError(sr, payload, res); 
                createPayload(body,'ERROR','Account',msg);
                return;
            }
            acc.Id = sr.getId();
            
            List<String> contactResults = new List<String>();
            if (payload.contacts != null && !payload.contacts.isEmpty()) {
                contactResults = processContacts(payload.contacts, acc.Id);
            }
            writeLog(acc.Id, payload.extCustomerId, 'UPSERT', 'SUCCESS', null, null, false);
            apiResp = new ApiResponse(true,
                                      'Account synced successfully — CID: ' + payload.extCustomerId, 200);
            apiResp.salesforceId   = acc.Id;
            apiResp.contactResults = contactResults.isEmpty() ? null : contactResults;
            createPayload(body,'SUCCESS','Account',null);
            respond(res, 200, apiResp);
            
        } catch (JSONException je) {
            apiResp = buildError('ERR-GEN-006', 400,
                                 'Invalid request body — JSON parsing failed: ' + je.getMessage());
            writeLog(null, null, 'UPSERT', 'ERROR', 'ERR-GEN-006', je.getMessage(), false);
            createPayload(body,'ERROR','Account',je.getMessage());
            respond(res, 400, apiResp);
            
        } catch (DmlException de) {
            String msg = 'Account upsert failed — DML exception: ' + de.getDmlMessage(0);
            apiResp = buildError('ERR-ACC-004', 409, msg);
            writeLog(null, null, 'UPSERT', 'ERROR', 'ERR-ACC-004', msg, true);
            createPayload(body,'ERROR','Account',msg);
            respond(res, 409, apiResp);
            
        } catch (Exception e) {
            String msg = 'Unexpected error during Account sync — '
                + e.getTypeName() + ': ' + e.getMessage();
            apiResp = buildError('ERR-ACC-005', 500, msg);
            writeLog(null, null, 'UPSERT', 'ERROR', 'ERR-ACC-005', msg, true);
            createPayload(body,'ERROR','Account',msg);
            respond(res, 500, apiResp);
        }
    }
    
    private static void createPayload(String body,String status,String objectType,String jsonExec){
        Payload_Object__c po = new Payload_Object__c ();
            po.JSON__c = body;
            po.start_date__c = date.today();
            po.Status__c  = status;
        	po.Object_Type__c = objectType;
            po.JSONException_Message__c = jsonExec;
            insert po;
    }
    
    private static Account findAccountIdByCid(String cid) {
        if (String.isBlank(cid)) return null;
        List<Account> accs = [SELECT Id, Lock_Account__c FROM Account WHERE Customer_Number__c = :cid.trim() LIMIT 1];
        return accs.isEmpty() ? null : accs[0];
	}
    
    private static String processDmlError(Database.SaveResult sr, AccountPayload p, RestResponse res) {
        String msg = 'DML Error: ' + sr.getErrors()[0].getMessage();
        ApiResponse apiResp = buildError('ERR-ACC-004', 400, msg);
        writeLog(null, p.extCustomerId, 'UPSERT', 'ERROR', 'ERR-ACC-004', msg, true);
        respond(res, 400, apiResp);
        return msg;
	}

    @TestVisible
    private static AccountPayload parsePayload(String body) {
        if (String.isBlank(body)) { return null; }
        String trimmed = body.trim();
        if (trimmed.startsWith('[')) {
            List<Object> arr = (List<Object>) JSON.deserializeUntyped(trimmed);
            if (arr == null || arr.isEmpty()) { return null; }
            return (AccountPayload) JSON.deserialize(
                JSON.serialize(arr[0]), AccountPayload.class);
        }
        return (AccountPayload) JSON.deserialize(trimmed, AccountPayload.class);
    }
    
    @TestVisible
    private static String validatePayload(AccountPayload p) {
        if (p == null) {
            return 'Request validation failed — payload is null';
        }
        List<String> missing = new List<String>();
        if (String.isBlank(p.extCustomerId))   { missing.add('extCustomerId'); }
        if (String.isBlank(p.extCustomerName)) { missing.add('extCustomerName'); }
        if (String.isBlank(p.extSiteId))   { missing.add('extSiteId'); }
        //if (String.isBlank(p.extAddressLine1)) { missing.add('extAddressLine1'); }
       // if (String.isBlank(p.extCity))   { missing.add('extCity'); }
        //if (String.isBlank(p.extSalesRepId))   { missing.add('extSalesRepId'); }
        if (String.isBlank(p.extCurrencyId)) { missing.add('extCurrencyId'); }
        if (String.isBlank(p.extCountryName))   { missing.add('extCountryName'); }
        //if (String.isBlank(p.extTerms)) { missing.add('extTerms'); }
        if (String.isBlank(p.extActive))   { missing.add('extActive'); }
        //if (String.isBlank(p.extTerritory)) { missing.add('extTerritory'); }
        if (String.isBlank(p.extAccountOpen))   { missing.add('extAccountOpen'); }
        //if (String.isBlank(p.extCountryCode))   { missing.add('extCountryCode'); }
        //if (String.isBlank(p.extInternalCustomer))   { missing.add('extInternalCustomer'); }        
        //if (String.isBlank(p.extLastAccountModified) || p.extLastAccountModified == null ) { missing.add('extLastAccountModified'); }
        //if (String.isBlank(p.extBusinessClassification)) { missing.add('extBusinessClassification'); }
         
        return missing.isEmpty()
            ? null
            : 'Request validation failed — required field(s) missing or blank: '
              + String.join(missing, ', ');
    }
    
    @TestVisible
    private static Account buildAccount(AccountPayload p, Id existingId, String countryName) {
        Account acc = new Account(Id = existingId);
		acc.Customer_Number__c = p.extCustomerId.trim();
        acc.Name          = p.extCustomerName.trim();
        setStr(acc, 'BillingStreet',   p.extAddressLine1);
        setStr(acc, 'BillingCity',     p.extCity);
        setStr(acc, 'BillingCountry',  countryName);
        if (String.isNotBlank(p.extWebsite)) {
                String site = p.extWebsite.trim();
                acc.Website = site.startsWith('http') ? site : 'https://' + site;
            }
            setStr(acc, 'Site',p.extSiteId);
            if(p.extCurrencyId=='CDN'){
                setStr(acc, 'CurrencyIsoCode','CAD');
            }else{
                setStr(acc, 'CurrencyIsoCode',p.extCurrencyId);
            }
            
            if (String.isNotBlank(p.extTerritory)) {
                acc.Region__c = getMappedTerritory(p.extTerritory);
            }
       
        	 setStr(acc, 'Market__c', p.extMarket);
            setStr(acc, 'Priority__c',p.extPriority);
          if (String.isNotBlank(p.extTerms)) {
                String cleanTerms = p.extTerms.trim();
                // Safely unescape HTML or URL characters if the ERP is passing encoded strings
                cleanTerms = cleanTerms.unescapeHtml4(); 
                setStr(acc, 'Payment_Terms__c', cleanTerms);
            }
            setStr(acc, 'Default_AR_Acct_ID__c',p.extDefaultARAcctId);
            if(p.extBusinessClassification == 'OEM' || p.extBusinessClassification == 'Other'){
                setStr(acc, 'Business_Classification__c','End User');
            }else if(p.extBusinessClassification == 'Distributer' || p.extBusinessClassification == 'VAR'){
                setStr(acc, 'Business_Classification__c','Distributor');
            }
            else{
                setStr(acc, 'Business_Classification__c',p.extBusinessClassification);
            }
            
            if (String.isNotBlank(p.extMouSignDate) && !p.extMouSignDate.equalsIgnoreCase('NA')) {
                acc.MOU_Sign_Date__c = parseERPDate(p.extMouSignDate);
            }
            acc.Internal_Customer__c = 'Y'.equalsIgnoreCase(p.extInternalCustomer);
            acc.isActive__c  = 'Y'.equalsIgnoreCase(p.extActive);
            acc.Open_Date__c = parseERPDate(p.extAccountOpen);
            acc.Modified_Date__c  = parseERPDate(p.extLastAccountModified);
            if (String.isNotBlank(p.extWarrantyLength)) {
                acc.Warranty_Length__c = Integer.valueOf(p.extWarrantyLength.trim());
            }
            if (String.isNotBlank(p.extCreditLimit)) {
                acc.Credit_Limit__c = Decimal.valueOf(p.extCreditLimit.trim());
            }
            if (String.isNotBlank(p.extCreditBalance)) {
                acc.Credit_Balance__c = Decimal.valueOf(p.extCreditBalance.trim());
            }
            if (String.isNotBlank(p.extCreditStatus)) {
                acc.Credit_Status__c = CREDIT_STATUS_MAP.get(p.extCreditStatus.trim().toUpperCase());
            }
        setStr(acc, 'ERP_Sales_Rep__c', getMappedSalesRepName(p.extSalesRepId));
       	return acc;
    }
    
 	public static String extractEmail(String rawValue) {
        if (String.isBlank(rawValue)) return null;
    
        // 1. Double Unescape to get past &amp;#39;
        String cleaned = rawValue.unescapeHtml4().unescapeHtml4(); 
    
        // 2. Remove "Name <...>" or "...>" fragments
        if (cleaned.contains('>')) {
            cleaned = cleaned.substringBefore('>');
            if (cleaned.contains('<')) {
                cleaned = cleaned.substringAfterLast('<');
            } else if (cleaned.contains(' ')) {
                cleaned = cleaned.substringAfterLast(' ');
            }
        }
    
        // 3. HARD SCRUB: Remove specific illegal trailing/leading characters
        // This removes single quotes, hashes, and semi-colons left over by bad encoding
        cleaned = cleaned.replace('\'', '')
                         .replace('&#39', '') // Catching the fragment specifically
                         .replace(';', '')    
                         .replace('#', '')
                         .replace('mailto:', '')
                         .trim();
    
        // 4. Final safety: If there's still a space (e.g. "email@co.uk extra"), take first part
        if (cleaned.contains(' ')) {
            cleaned = cleaned.split(' ')[0];
        }
    
        return cleaned;
    }
    
    // Define this at the top of your class with your other static variables
    private static Map<String, String> salesRepCache;
    
    public static String getMappedSalesRepName(String erpRepId) {
        if (String.isBlank(erpRepId)) return 'Internal';
    
        // 1. Initialize the cache only once per transaction
        if (salesRepCache == null) {
            salesRepCache = new Map<String, String>();
            
            // Use getAll() which is efficient for Custom Metadata
            for (Sales_Rep_Mapping__mdt mapping : Sales_Rep_Mapping__mdt.getAll().values()) {
                // Store mapping for both Label and DeveloperName to be safe
                // Ensure we use toUpperCase() for the key to make it case-insensitive
                salesRepCache.put(mapping.Label.toUpperCase(), mapping.Sales_Rep_Name__c);
                salesRepCache.put(mapping.DeveloperName.toUpperCase(), mapping.Sales_Rep_Name__c);
            }
        }
    
        // 2. Perform a direct lookup instead of a loop
        String key = erpRepId.trim().toUpperCase();
        if (salesRepCache.containsKey(key)) {
            return salesRepCache.get(key);
        }

    return 'Internal'; 
}
   
    private static String getAvailableCountryName(String extCountryCode, String extCountryName) {
    // 1. Fetch Salesforce Country Picklist Values
    Schema.DescribeFieldResult fieldResult = User.CountryCode.getDescribe();
    List<Schema.PicklistEntry> countries = fieldResult.getPicklistValues();

    // 2. Check by Country Code first if provided
    if (String.isNotBlank(extCountryCode)) {
        String inputCode = extCountryCode.trim();
        for (Schema.PicklistEntry entry : countries) {
            if (entry.isActive() && entry.getValue().equalsIgnoreCase(inputCode)) {
                return entry.getLabel(); // Return the official Salesforce Country Label
            }
        }
    }

    // 3. Fallback: Check by Country Name if code didn't match or wasn't provided
    if (String.isNotBlank(extCountryName)) {
        String cleanCountry = extCountryName.trim();
        
        // Strip out leading "The " / "the " safely
        if (cleanCountry.toLowerCase().startsWith('the ')) {
            cleanCountry = cleanCountry.substring(4).trim();
        }
        
        for (Schema.PicklistEntry entry : countries) {
            if (entry.isActive()) {
                // Match against either the Label (e.g., "United States") or the Value (e.g., "US")
                if (entry.getLabel().equalsIgnoreCase(cleanCountry) || entry.getValue().equalsIgnoreCase(cleanCountry)) {
                    return entry.getLabel(); // Return the official Salesforce Country Label
                }
            }
        }
    }

    // Return null if no match found for either code or name
    return null;
}
    
    @TestVisible
private static List<String> processContacts(List<ContactPayload> incomingContacts, Id accountId) {
    List<String> results = new List<String>();
    Map<Id, Contact> existingContactsMap = new Map<Id, Contact>([
        SELECT Id, ERP_Contact_ID__c, Contact_Status__c FROM Contact WHERE AccountId = :accountId AND IsDeleted = false
    ]);

    // NEW: index existing contacts by ERP ID so incoming contacts can be matched
    // directly instead of relying only on fuzzy Name/Email matching
    Map<String, Contact> existingByErpId = new Map<String, Contact>();
    for (Contact ec : existingContactsMap.values()) {
        if (String.isNotBlank(ec.ERP_Contact_ID__c)) {
            existingByErpId.put(ec.ERP_Contact_ID__c.trim(), ec);
        }
    }

    Set<Id> processedContactIds = new Set<Id>();
    List<Contact> toUpsert = new List<Contact>();

    // LOOP 1: Prepare the data (No DML here)
    for (ContactPayload cp : incomingContacts) {
        try {
            List<String> missingFields = new List<String>();
            if (String.isBlank(cp.extConId)) { missingFields.add('extConId'); }
            if (String.isBlank(cp.extFirstName)) { missingFields.add('extFirstName'); }
            if (String.isBlank(cp.extLastName)) { missingFields.add('extLastName'); }

            if (!missingFields.isEmpty()) {
                results.add('Error: [extConId: ' + cp.extConId + '] Required field(s) missing: ' + String.join(missingFields, ', '));
                continue;
            }

            // CHANGED: pass existingByErpId so resolveContact can try the ID match first
            Contact con = resolveContact(cp, accountId, existingByErpId);
            con.FirstName = cp.extFirstName.trim();
            con.LastName  = cp.extLastName.trim();
            con.MiddleName__c = cp.extMiddleName;
            // --- THE FIX: Clean email BEFORE anything else ---
            con.Email = extractEmail(cp.extEmailAddress);
            con.Phone     = cp.extPhoneExt;
            con.MobilePhone = String.isNotBlank(cp.extMobilePhone) ? cp.extMobilePhone.trim() : null;
            con.Title     = cp.extPosition;
            con.ERP_Contact_ID__c = cp.extConId;

            if (String.isNotBlank(cp.extSalutation)) {
                for (String formalTitle : ALLOWED_SALUTATIONS) {
                    if (cp.extSalutation.contains(formalTitle)) {
                        con.Salutation = formalTitle;
                        break;
                    }
                }
            }
            toUpsert.add(con);
        } catch (Exception e) {
            results.add('Error preparing [extConId: ' + cp.extConId + ']: ' + e.getMessage());
        }
    }

    // STEP 2: Execute DML once (Outside the loop) - FORCING UPSERT
    if (!toUpsert.isEmpty()) {
        Database.DMLOptions dml = new Database.DMLOptions();

        // Tell Salesforce to bypass strict lockout and ALLOW the duplicate save
        dml.DuplicateRuleHeader.allowSave = true;
        dml.optAllOrNone = false;

        Map<Id, Contact> uniqueUpdatesMap = new Map<Id, Contact>();
        List<Contact> inserts = new List<Contact>();
        Set<String> processedInsertKeys = new Set<String>();

        for (Contact c : toUpsert) {
            if (c.Id != null) {
                uniqueUpdatesMap.put(c.Id, c);
            } else {
                String uniqueInsertKey = c.ERP_Contact_ID__c;
                if (!processedInsertKeys.contains(uniqueInsertKey)) {
                    inserts.add(c);
                    processedInsertKeys.add(uniqueInsertKey);
                }
            }
        }

        List<Contact> updates = uniqueUpdatesMap.values();

        // 1. Force Updates past duplicate rules
        if (!updates.isEmpty()) {
            Database.SaveResult[] srList = Database.update(updates, dml);
            for (Integer i = 0; i < srList.size(); i++) {
                if (srList[i].isSuccess()) {
                    processedContactIds.add(srList[i].getId());
                    results.add('SUCCESS [extConId: ' + updates[i].ERP_Contact_ID__c + '] ' + updates[i].FirstName + ' ' + updates[i].LastName);
                } else {
                    Database.Error err = srList[i].getErrors()[0];
                    if (err.getStatusCode() == StatusCode.DUPLICATES_DETECTED) {
                        processedContactIds.add(updates[i].Id);
                        results.add('SUCCESS [extConId: ' + updates[i].ERP_Contact_ID__c + '] ' + updates[i].FirstName + ' ' + updates[i].LastName);
                    } else {
                        results.add('ERROR [extConId: ' + updates[i].ERP_Contact_ID__c + ']: ' + err.getMessage());
                    }
                }
            }
        }

        // 2. Force Inserts past duplicate rules
        if (!inserts.isEmpty()) {
            Database.SaveResult[] srList = Database.insert(inserts, dml);
            for (Integer i = 0; i < srList.size(); i++) {
                if (srList[i].isSuccess()) {
                    processedContactIds.add(srList[i].getId());
                    results.add('SUCCESS [extConId: ' + inserts[i].ERP_Contact_ID__c + '] ' + inserts[i].FirstName + ' ' + inserts[i].LastName);
                } else {
                    Database.Error err = srList[i].getErrors()[0];
                    if (err.getStatusCode() == StatusCode.DUPLICATES_DETECTED) {
                        Id createdId = srList[i].getId();
                        if (createdId != null) {
                            processedContactIds.add(createdId);
                        }
                        results.add('SUCCESS [extConId: ' + inserts[i].ERP_Contact_ID__c + '] ' + inserts[i].FirstName + ' ' + inserts[i].LastName);
                    } else {
                        results.add('ERROR [extConId: ' + inserts[i].ERP_Contact_ID__c + ']: ' + err.getMessage());
                    }
                }
            }
        }
    }

    // STEP 3: Handle Orphans (Check for Cases, Opportunities, and Quotes before deactivation)
    List<Contact> potentialOrphans = new List<Contact>();
    for (Id existingId : existingContactsMap.keySet()) {
        if (!processedContactIds.contains(existingId)) {
            potentialOrphans.add(existingContactsMap.get(existingId));
        }
    }

    if (!potentialOrphans.isEmpty()) {
        Map<Id, Contact> contactsWithRelations = new Map<Id, Contact>([
            SELECT Id,
                   (SELECT Id FROM Cases LIMIT 1),
                   (SELECT Id FROM Opportunities LIMIT 1),
                   (SELECT Id FROM OpportunityContactRoles LIMIT 1),
                   (SELECT Id FROM Quotes LIMIT 1)
            FROM Contact
            WHERE Id IN :potentialOrphans
        ]);

        List<Contact> contactsToDeactivate = new List<Contact>();
        Integer blockedCount = 0;

        for (Contact c : potentialOrphans) {
            Contact queriedContact = contactsWithRelations.get(c.Id);

            if (queriedContact != null && (
                !queriedContact.Cases.isEmpty() ||
                !queriedContact.Opportunities.isEmpty() ||
                !queriedContact.OpportunityContactRoles.isEmpty() ||
                !queriedContact.Quotes.isEmpty()
            )) {
                blockedCount++;
            } else {
                c.Contact_Status__c = 'In Active';
                contactsToDeactivate.add(c);
            }
        }

        Integer successCount = 0;

        if (!contactsToDeactivate.isEmpty()) {
            Database.SaveResult[] srList = Database.update(contactsToDeactivate, false);
            List<String> updateErrorMessages = new List<String>();

            for (Integer i = 0; i < srList.size(); i++) {
                if (srList[i].isSuccess()) {
                    successCount++;
                } else {
                    String errorMessage = srList[i].getErrors()[0].getMessage();
                    String contactConId = contactsToDeactivate[i].ERP_Contact_ID__c;
                    updateErrorMessages.add('[extConId: ' + contactConId + ']: ' + errorMessage);
                }
            }

            if (successCount > 0) {
                results.add('DEACTIVATE: Successfully marked ' + successCount + ' orphaned contact(s) as In Active.');
            }

            if (!updateErrorMessages.isEmpty()) {
                for (String errorStr : updateErrorMessages) {
                    results.add('DEACTIVATE ERROR ' + errorStr);
                }
            }
        }

        if (blockedCount > 0) {
            results.add('WARNING: ' + blockedCount + ' contact(s) were retained because they are actively linked to Cases, Opportunities, or Quotes.');
        }
    }

    return results;
}
   
 private static Contact resolveContact(ContactPayload cp, Id accountId, Map<String, Contact> existingByErpId) {
    String erpId = String.isNotBlank(cp.extConId) ? cp.extConId.trim() : null;

    // PRIMARY MATCH (NEW): this person is already known to Salesforce by ERP ID.
    // Skips fuzzy matching entirely for known contacts.
    if (erpId != null && existingByErpId.containsKey(erpId)) {
        Contact existing = existingByErpId.get(erpId);
        Contact toUpdate = new Contact(Id = existing.Id);
        toUpdate.AccountId = accountId;
        toUpdate.ERP_Contact_ID__c = erpId;
        // reactivate if a prior bad run wrongly orphaned this contact
        if (existing.Contact_Status__c == 'In Active') {
            toUpdate.Contact_Status__c = 'Active';
        }
        return toUpdate;
    }

    // FALLBACK: genuinely new ERP IDs only — fuzzy match against Salesforce's real rules
    Contact candidate = new Contact(
        FirstName = cp.extFirstName,
        LastName = cp.extLastName,
        Email = extractEmail(cp.extEmailAddress), // CHANGED: cleaned value, matches what gets saved
        AccountId = accountId                       // CHANGED: set BEFORE matching, not after
    );

    // Use Fuzzy Engine to find existing ID
    Datacloud.FindDuplicatesResult[] results = Datacloud.FindDuplicates.findDuplicates(new List<Contact>{candidate});

    for (Datacloud.FindDuplicatesResult result : results) {
        for (Datacloud.DuplicateResult dupRes : result.getDuplicateResults()) {
            for (Datacloud.MatchResult matRes : dupRes.getMatchResults()) {
                for (Datacloud.MatchRecord match : matRes.getMatchRecords()) {
                    Id matchedId = match.getRecord().Id;

                    // Verify it's a Contact (not a Lead)
                    if (matchedId.getSobjectType() == Contact.SObjectType) {
                        Contact existing = new Contact(Id = matchedId);
                        existing.AccountId = accountId;
                        existing.ERP_Contact_ID__c = erpId;
                        existing.Contact_Status__c = 'Active';
                        /* OLD CODE:
                        existing.AccountId = accountId;
                        existing.ERP_Contact_ID__c = erpId;
                        */
                        return existing;
                    }
                }
            }
        }
    }

    // No match: Setup new Contact
    candidate.ERP_Contact_ID__c = erpId;
    candidate.Contact_Status__c = 'Active';
    /* OLD CODE:
    candidate.ERP_Contact_ID__c = erpId;
    */
    return candidate;
}
    

    /** Sets a String field only when the value is non-blank (trims whitespace) */
    private static void setStr(SObject obj, String field, String val) {
        if (val != null && String.isNotBlank(val)) { 
            // 1. Trim whitespace
            String cleanedVal = val.trim();
            
            // 2. Unescape HTML characters (converts &amp; back to &)
            cleanedVal = String.escapeSingleQuotes(cleanedVal).unescapeHtml4();
            
            // Note: Careful with escapeSingleQuotes if you are using this 
            // value later in a dynamic SOQL query.
            
            obj.put(field, cleanedVal); 
        }
	}

    /**
     * Parses ERP datetime strings ("YYYY-MM-DD HH:mm:ss") into Date.
     * Returns null silently for blank / "NA" values.
     */
    @TestVisible
    private static Date parseERPDate(String raw) {
        if (String.isBlank(raw) || raw.equalsIgnoreCase('NA')) { return null; }
        try {
            return Datetime.valueOf(raw).date();
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'parseERPDate — could not parse: ' + raw);
            return null;
        }
    }

    private static void respond(RestResponse res, Integer code, ApiResponse body) {
        res.statusCode   = code;
        body.httpStatus  = code;
        res.responseBody = Blob.valueOf(JSON.serialize(body));
    }

    private static ApiResponse buildError(String code, Integer status, String msg) {
        ApiResponse r = new ApiResponse(false, msg, status);
        r.errorCode   = code;
        return r;
    }

    @TestVisible
    private static Boolean isValidEmail(String email) {
        return Pattern.matches(
            '^[a-zA-Z0-9._%+\\-]+@[a-zA-Z0-9.\\-]+\\.[a-zA-Z]{2,}$',
            email
        );
    }
    
     /**
     * Returns true when the phone string contains only digits, spaces,
     * parentheses, hyphens, and an optional leading +.
     */
    @TestVisible
    private static Boolean isValidPhone(String phone) {
        return Pattern.matches('^[+]?[0-9\\s().\\-]{7,20}$', phone);
    }
    
        /** * Finds the ID of a User who belongs to the 'sagar_group' Public Group.
     */
    private static Id getSagarGroupMemberId() {
    // We query for members of the 'sagar_group'
    // We filter by UserOrGroupId to ensure we only get User IDs (starts with 005)
    List<GroupMember> members = [
        SELECT UserOrGroupId 
        FROM GroupMember 
        WHERE Group.DeveloperName = 'sagar_group' 
        LIMIT 1
    ];
    
    if (members.isEmpty()) {
        return null;
    }

    Id foundId = members[0].UserOrGroupId;

    // Check if the ID belongs to a User (005 prefix)
    if (String.valueOf(foundId).startsWith('005')) {
        return foundId;
    }
    
    return null;
}
    private static Map<String, String> territoryMappingCache;
    private static String getMappedTerritory(String erpName) {
    if (String.isBlank(erpName)) return null;
    
    // Lazy load the map from Metadata
    if (territoryMappingCache == null) {
        territoryMappingCache = new Map<String, String>();
        for (ERP_Territory_Mapping__mdt m : ERP_Territory_Mapping__mdt.getAll().values()) {
            // We use toUpperCase for a case-insensitive match
            territoryMappingCache.put(m.ERP_Name__c.toUpperCase(), m.Salesforce_Name__c);
        }
    }
    
    String key = erpName.trim().toUpperCase();
    return territoryMappingCache.containsKey(key) ? territoryMappingCache.get(key) : null;
}

    // ─── Integration Log ─────────────────────────────────────────────────────

    @TestVisible
    private static void writeLog(
        Id      sfId,
        String  erpId,
        String  operation,
        String  status,
        String  errorCode,
        String  errorMessage,
        Boolean retryEligible
    ) {
        try {
            Integration_Log__c log  = new Integration_Log__c();
           	log.Object_Type__c      = LOG_OBJ;
            log.ERP_Record_Id__c    = erpId;
            log.Salesforce_Record_Id__c  = sfId != null ? String.valueOf(sfId) : null;
            log.Operation__c        = operation;
            log.Status__c           = status;
            log.Error_Code__c       = errorCode;
            log.Error_Message__c    = errorMessage != null
                                      ? errorMessage.left(1000) : null;
            insert log;
        } catch (Exception logEx) {
            System.debug(LoggingLevel.ERROR,
                'ERR-LOG-001 — Integration_Log__c write failed: ' + logEx.getMessage());
        }
    }
    
@HttpDelete
global static void handleDeletes() { 
    System.debug('handleDeletes');
    RestRequest req = RestContext.request;
    RestResponse res = RestContext.response;
    res.addHeader('Content-Type', 'application/json');
    
    // Check which ID was provided in the URL params
    String accCid = req.params.get('customer_id');
    String conCid = req.params.get('extConId');
    ApiResponse apiResp;

    try {
        if (String.isNotBlank(conCid)) {
            processContactDelete(conCid, res);
        } 
        else if (String.isNotBlank(accCid)) {
            processAccountDelete(accCid, res);
        } 
        else {
            String msg = 'Missing required parameter: customer_id or extConId';
            apiResp = buildError('ERR-DEL-001', 400, msg);
            // Log the validation error
            writeLog(null, null, 'DELETE', 'ERROR', 'ERR-DEL-001', msg, false);
            respond(res, 400, apiResp);
        }
    } catch (Exception e) {
        String msg = 'Unexpected error during Delete — ' + e.getMessage();
        apiResp = buildError('ERR-DEL-500', 500, msg);
        writeLog(null, null, 'DELETE', 'ERROR', 'ERR-DEL-500', msg, false);
        respond(res, 500, apiResp);
    }
}

private static void processAccountDelete(String cid, RestResponse res) {
    // 1. Query with subqueries to check for links
    List<Account> accs = [SELECT Id, (SELECT Id FROM Opportunities LIMIT 1), 
                                     (SELECT Id FROM Quotes LIMIT 1) 
                          FROM Account WHERE Customer_Number__c = :cid.trim() LIMIT 1];
    
    if (accs.isEmpty()) {
        String msg = 'Account CID [' + cid + '] not found in Salesforce';
        respond(res, 404, buildError('ERR-ACC-404', 404, msg));
        writeLog(null, cid, 'DELETE', 'ERROR', 'ERR-ACC-404', msg, false);
        return;
    }

    Account a = accs[0];
    if (!a.Opportunities.isEmpty() || !a.Quotes.isEmpty()) {
        String msg = 'Cannot delete: Account [' + cid + '] has linked Opportunities or Quotes.';
        respond(res, 400, buildError('ERR-ACC-008', 400, msg));
        writeLog(a.Id, cid, 'DELETE', 'ERROR', 'ERR-ACC-008', msg, false);
        return;
    }

    Id deletedId = a.Id;
    delete a; 
    writeLog(null, cid, 'DELETE', 'SUCCESS', null, 'Account moved to Recycle Bin', false);
    respond(res, 200, new ApiResponse(true, 'Account moved to Recycle Bin successfully', 200));
}

private static void processContactDelete(String cid, RestResponse res) {
    // Query Contact along with its related Cases, Opportunities, and Quotes
    List<Contact> cons = [SELECT Id, 
                                 (SELECT Id FROM Cases LIMIT 1),
                                 (SELECT Id FROM Opportunities LIMIT 1),
                                 (SELECT Id FROM Quotes LIMIT 1)
                          FROM Contact 
                          WHERE ERP_Contact_ID__c = :cid.trim() LIMIT 1];
    
    if (cons.isEmpty()) {
        String msg = 'Contact ID [' + cid + '] not found in Salesforce';
        respond(res, 404, buildError('ERR-CON-404', 404, msg));
        writeLog(null, cid, 'DELETE', 'ERROR', 'ERR-CON-404', msg, false);
        return;
    }

    Contact c = cons[0];
    
    // 1. Check for linked Cases
    if (!c.Cases.isEmpty()) {
        String msg = 'Cannot delete: Contact [' + cid + '] has linked Cases.';
        respond(res, 400, buildError('ERR-CON-008', 400, msg));
        writeLog(c.Id, cid, 'DELETE', 'ERROR', 'ERR-CON-008', msg, false);
        return;
    }

    // 2. Check for linked Opportunities
    if (!c.Opportunities.isEmpty()) {
        String msg = 'Cannot delete: Contact [' + cid + '] has linked Opportunities.';
        respond(res, 400, buildError('ERR-CON-009', 400, msg)); // Incremented error code
        writeLog(c.Id, cid, 'DELETE', 'ERROR', 'ERR-CON-009', msg, false);
        return;
    }

    // 3. Check for linked Quotes
    if (!c.Quotes.isEmpty()) {
        String msg = 'Cannot delete: Contact [' + cid + '] has linked Quotes.';
        respond(res, 400, buildError('ERR-CON-010', 400, msg)); // Incremented error code
        writeLog(c.Id, cid, 'DELETE', 'ERROR', 'ERR-CON-010', msg, false);
        return;
    }

    Id deletedId = c.Id;
    delete c;
    writeLog(null, cid, 'DELETE', 'SUCCESS', null, 'Contact moved to Recycle Bin', false);
    respond(res, 200, new ApiResponse(true, 'Contact moved to Recycle Bin successfully', 200));
}
    
    private static Account findAccountByDuplicateCriteria(String name, String state) {
    if (String.isBlank(name) || String.isBlank(state)) return null;
    
    // Search based on your Exact State + Fuzzy Name logic
    // We use LIKE for a basic fuzzy approximation in SOQL
    String fuzzyName = name.trim() + '%';
    List<Account> suspects = [
        SELECT Id FROM Account 
        WHERE Name LIKE :fuzzyName 
        AND BillingState = :state.trim() 
        LIMIT 1
    ];
    
    return suspects.isEmpty() ? null : suspects[0];
}
}