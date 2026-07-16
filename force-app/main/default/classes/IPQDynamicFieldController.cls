/**
 * @description       : IPQ Dynamic Field Controller
 * @author            : Expert LWC Developer
 * @last modified on  : 06-15-2026
**/
public with sharing class IPQDynamicFieldController {

    // ===================================================================
    // REUSABLE REGION LOGIC – now works for BOTH normal update AND clone
    // ===================================================================
    public static void applyRegionBasedTechnicalOwner(Quote quoteRecord, Map<String, Object> fieldValues) {
        if (fieldValues == null || !fieldValues.containsKey('Region__c')) {
            return;
        }

        Object regionObj = fieldValues.get('Region__c');
        String region = (regionObj != null) ? String.valueOf(regionObj).trim() : null;
        System.debug('🔍 Region value received for Technical Owner assignment: ' + region);

        if (String.isNotBlank(region)) {
            try {
                Region_Based_Technical_Sales_User__mdt mdtRecord = [
                    SELECT Technical_Sales_Owner__c 
                    FROM Region_Based_Technical_Sales_User__mdt 
                    WHERE Region__c = :region 
                    LIMIT 1
                ];

                if (mdtRecord != null && String.isNotBlank(mdtRecord.Technical_Sales_Owner__c)) {
                    String username = mdtRecord.Technical_Sales_Owner__c.trim();
                    List<User> users = [
                        SELECT Id 
                        FROM User 
                        WHERE Username = :username 
                        LIMIT 1
                    ];
                    if (!users.isEmpty()) {
                        quoteRecord.put('Technical_Sales_Owner__c', users[0].Id);
                        System.debug('✅ Technical_Sales_Owner__c set to: ' + users[0].Id);
                    } else {
                        System.debug('⚠️ User not found for username: ' + username);
                    }
                } else {
                    System.debug('⚠️ No CMDT record found for Region: ' + region);
                }
            } catch (Exception cmdtEx) {
                System.debug('❌ Error in Region CMDT lookup: ' + cmdtEx.getMessage());
                // Never block save
            }
        }
    }

    @AuraEnabled(cacheable=true)
    public static Quote getOpportunityFromQuote(Id quoteId) {
        if (String.isBlank(quoteId)) return null;
        
        Quote q = [SELECT OpportunityId, Opportunity.Name, Opportunity.Probability, Opportunity.Region__c,
                          QuoteAccountId, QuoteAccount.Name, QuoteAccount.BillingCountry,
                          End_Customer__r.Name, End_Customer__c 
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1];
        
        return q;
    }

    @AuraEnabled
    public static Map<String, Object> getQuoteFieldValues(Id quoteId, List<String> fieldApiNames) {
        if (quoteId == null || fieldApiNames == null || fieldApiNames.isEmpty()) {
            return new Map<String, Object>();
        }

        String fieldsCsv = String.join(fieldApiNames, ', ');
        String query = 'SELECT Id, ' + fieldsCsv + ' FROM Quote WHERE Id = :quoteId LIMIT 1';

        Quote q;
        try {
            q = Database.query(query);
        } catch (Exception e) {
            System.debug('Error querying Quote: ' + e.getMessage());
            return new Map<String, Object>();
        }

        Map<String, Object> result = new Map<String, Object>();
        for (String api : fieldApiNames) {
            result.put(api, q.get(api));
        }
        
        return result;
    }

    @AuraEnabled
    public static void updateQuoteFields(Id quoteId, Map<String, Object> fieldValues) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote ID is required.');
        }
        if (fieldValues == null || fieldValues.isEmpty()) {
            throw new AuraHandledException('No fields to update.');
        }

        try {
            Quote q = new Quote(Id = quoteId);

            Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Quote.fields.getMap();

            for (String fieldApi : fieldValues.keySet()) {
                Object rawValue = fieldValues.get(fieldApi);
                if (rawValue == null) continue;

                Schema.SObjectField fieldToken = fieldMap.get(fieldApi);
                if (fieldToken == null) continue;

                Schema.DescribeFieldResult describe = fieldToken.getDescribe();
                Schema.DisplayType fieldType = describe.getType();

                String strVal = null;
                if (rawValue instanceof String) {
                    strVal = (String) rawValue;
                }

                if (fieldType == Schema.DisplayType.Date && strVal != null) {
                    if (String.isNotBlank(strVal)) {
                        q.put(fieldApi, Date.valueOf(strVal));
                    } else {
                        q.put(fieldApi, null);
                    }
                } else if (fieldType == Schema.DisplayType.DateTime && strVal != null) {
                    if (String.isNotBlank(strVal)) {
                        q.put(fieldApi, Datetime.valueOfGmt(strVal.replace('T', ' ')));
                    } else {
                        q.put(fieldApi, null);
                    }
                } else if ((fieldType == Schema.DisplayType.Currency ||
                            fieldType == Schema.DisplayType.Double ||
                            fieldType == Schema.DisplayType.Percent) && strVal != null) {
                    if (String.isNotBlank(strVal)) {
                        try {
                            Decimal decVal = Decimal.valueOf(strVal);
                            q.put(fieldApi, decVal);
                        } catch (Exception e) {
                            throw new AuraHandledException('Invalid number format for field ' + fieldApi + ': ' + strVal);
                        }
                    } else {
                        q.put(fieldApi, null);
                    }
                } else if (fieldType == Schema.DisplayType.Integer && strVal != null) {
                    if (String.isNotBlank(strVal)) {
                        try {
                            Integer intVal = Integer.valueOf(strVal);
                            q.put(fieldApi, intVal);
                        } catch (Exception e) {
                            throw new AuraHandledException('Invalid integer format for field ' + fieldApi + ': ' + strVal);
                        }
                    } else {
                        q.put(fieldApi, null);
                    }
                } else if (fieldType == Schema.DisplayType.Boolean && rawValue != null) {
                    if (rawValue instanceof Boolean) {
                        q.put(fieldApi, (Boolean) rawValue);
                    } else if (rawValue instanceof String) {
                        String boolStr = ((String) rawValue).toLowerCase();
                        q.put(fieldApi, boolStr == 'true' || boolStr == '1' || boolStr == 'yes');
                    }
                } else if (fieldType == Schema.DisplayType.MultiPicklist && rawValue instanceof List<Object>) {
                    List<String> values = new List<String>();
                    for (Object o : (List<Object>) rawValue) {
                        if (o != null) values.add(String.valueOf(o));
                    }
                    q.put(fieldApi, String.join(values, ';'));
                } else {
                    q.put(fieldApi, rawValue);
                }
            }

            applyRegionBasedTechnicalOwner(q, fieldValues);

            // ✅ GENERATE IPQ NUMBER HERE — only if Quote doesn't already have one
            Quote existingQuote = [SELECT IPQ_Number__c FROM Quote WHERE Id = :quoteId LIMIT 1];
            if (String.isBlank(existingQuote.IPQ_Number__c)) {
                q.IPQ_Number__c = generateNextIPQNumber();
                System.debug('Generated IPQ_Number__c: ' + q.IPQ_Number__c + ' for Quote: ' + quoteId);
            }

            update q;

            // Send acknowledgement email — skip for Draft saves
            // String subStage = (String) fieldValues.get('IPQ_Sub_Stage__c');
            // if (subStage != null && subStage != 'IPQ Draft') {
            //     EmailTemplate emailTemplateObj = [
            //         SELECT Id FROM EmailTemplate
            //         WHERE DeveloperName = 'IPQ_Approval_acknowledgement_Email'
            //         LIMIT 1
            //     ];
            //     Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{
            //         CustomizationLineItemController.createMail(
            //             q.Technical_Sales_Owner__c, q.Id, emailTemplateObj.Id
            //         )
            //     });
            // }

        } catch (Exception e) {
            throw new AuraHandledException('Error updating Quote: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<ComboboxOption> getReportingToUsers() {
        List<ComboboxOption> options = new List<ComboboxOption>();

        try {
            List<User> users = [
                SELECT Id, Name 
                FROM User 
                WHERE UserRole.Name = 'CEO' AND IsActive = true 
                ORDER BY Name ASC
            ];

            for (User u : users) {
                options.add(new ComboboxOption(u.Name, u.Id));
            }
        } catch (Exception e) {
            System.debug('Error in getReportingToUsers: ' + e.getMessage());
        }

        return options;
    }

    @AuraEnabled
    public static void saveAttachments(Id quoteId, List<Id> contentDocumentIds) {
        if (quoteId == null || contentDocumentIds == null || contentDocumentIds.isEmpty()) {
            return;
        }

        List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
        List<ContentDocument> cdsToUpdate = new List<ContentDocument>();
        List<ContentVersion> cvsToUpdate = new List<ContentVersion>();

        for (Id docId : contentDocumentIds) {
            ContentDocument cd = [SELECT Id, Title, FileExtension FROM ContentDocument WHERE Id = :docId LIMIT 1];

            String originalTitle = cd.Title;
            Integer dotIndex = originalTitle.lastIndexOf('.');
            String baseName = dotIndex > -1 ? originalTitle.substring(0, dotIndex) : originalTitle;
            String extension = cd.FileExtension != null ? '.' + cd.FileExtension : '';
            cd.Title = baseName + '_IPQ' + extension;
            cdsToUpdate.add(cd);

            ContentVersion cv = [SELECT Id, PathOnClient FROM ContentVersion WHERE ContentDocumentId = :docId AND IsLatest = true LIMIT 1];
            cvsToUpdate.add(cv);

            ContentDocumentLink cdl = new ContentDocumentLink(
                ContentDocumentId = docId,
                LinkedEntityId = quoteId,
                ShareType = 'V',
                Visibility = 'AllUsers'
            );
            linksToInsert.add(cdl);
        }

        if (!cdsToUpdate.isEmpty()) update cdsToUpdate;
        if (!cvsToUpdate.isEmpty()) update cvsToUpdate;
        if (!linksToInsert.isEmpty()) insert linksToInsert;
    }

    // New method for cloning attachments without renaming
    private static void cloneAttachments(Id newQuoteId, List<Id> contentDocumentIds) {
        if (newQuoteId == null || contentDocumentIds == null || contentDocumentIds.isEmpty()) {
            return;
        }

        List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();

        for (Id docId : contentDocumentIds) {
            ContentDocumentLink cdl = new ContentDocumentLink(
                ContentDocumentId = docId,
                LinkedEntityId = newQuoteId,
                ShareType = 'V',
                Visibility = 'AllUsers'
            );
            linksToInsert.add(cdl);
        }

        if (!linksToInsert.isEmpty()) insert linksToInsert;
    }

    @AuraEnabled
    public static void deleteFile(Id contentDocumentId) {
        if (contentDocumentId == null) {
            throw new AuraHandledException('Content Document ID is required.');
        }
        delete [SELECT Id FROM ContentDocument WHERE Id = :contentDocumentId];
    }

        @AuraEnabled(cacheable=true)
        public static List<FieldConfigWrapper> getFieldConfigs() {
            List<FieldConfigWrapper> results = new List<FieldConfigWrapper>();

            Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Quote.fields.getMap();

            for (IPQ_Field_Config__mdt cfg : [SELECT Label,UI_Label__c, Api__c, datatype__c, isActive__c,
                    Sequence__c,IsRequired__c,Section__c FROM IPQ_Field_Config__mdt
                WHERE isActive__c = true ORDER BY Sequence__c ASC NULLS LAST]) {

                FieldConfigWrapper wrap = new FieldConfigWrapper(
                    cfg.UI_Label__c,
                    cfg.Api__c,
                    cfg.Datatype__c
                );
                wrap.sequence = cfg.Sequence__c;
                wrap.isRequired  = cfg.IsRequired__c;
                wrap.section = String.isNotBlank(cfg.Section__c) ? cfg.Section__c.trim() : null;

                if (cfg.Datatype__c == 'Picklist' || cfg.Datatype__c == 'Multi Picklist') {
                    String api = cfg.Api__c;
                    if (fieldMap.containsKey(api)) {
                        Schema.DescribeFieldResult dfr = fieldMap.get(api).getDescribe();
                        if (dfr.isUpdateable()) {
                            List<Schema.PicklistEntry> ple = dfr.getPicklistValues();
                            List<ComboboxOption> opts = new List<ComboboxOption>();
                            for (Schema.PicklistEntry entry : ple) {
                                if (entry.isActive()) {
                                    opts.add(new ComboboxOption(entry.getLabel(), entry.getValue()));
                                }
                            }
                            wrap.options = opts;
                            wrap.isMultiSelect = (cfg.Datatype__c == 'Multi Picklist');
                        }
                    }
                }

                if (cfg.Datatype__c == 'Reference') {
                    String api = cfg.Api__c;
                    if (fieldMap.containsKey(api)) {
                        Schema.DescribeFieldResult dfr = fieldMap.get(api).getDescribe();
                        if (dfr.isUpdateable() && dfr.getType() == Schema.DisplayType.Reference) {
                            List<Schema.SObjectType> relatedObjects = dfr.getReferenceTo();
                            if (!relatedObjects.isEmpty()) {
                                Schema.SObjectType targetType = relatedObjects.get(0);
                                wrap.referenceTo = targetType.getDescribe().getName();
                                String relatedObjectName = targetType.getDescribe().getName();

                                String query = 'SELECT Id, Name FROM ' + String.escapeSingleQuotes(relatedObjectName) +
                                            ' ORDER BY Name ASC LIMIT 20';
                                List<SObject> relatedRecords = Database.query(query);

                                List<ComboboxOption> opts = new List<ComboboxOption>();
                                for (SObject rec : relatedRecords) {
                                    String displayName = (String)rec.get('Name');
                                    if (String.isBlank(displayName)) displayName = (String)rec.get('Id');
                                    opts.add(new ComboboxOption(displayName, (String)rec.get('Id')));
                                }
                                wrap.options = opts;
                            }
                        }
                    }
                }

                results.add(wrap);
            }

            return results;
        }

    public static void assignFieldValue(SObject record, String fieldApi, Object rawValue) {
        if (rawValue == null || record.getSObjectType().getDescribe().fields.getMap().get(fieldApi) == null) {
            return;
        }

        Map<String, Schema.SObjectField> fieldMap = record.getSObjectType().getDescribe().fields.getMap();
        Schema.SObjectField fieldToken = fieldMap.get(fieldApi);
        Schema.DescribeFieldResult describe = fieldToken.getDescribe();
        Schema.DisplayType fieldType = describe.getType();

        String strVal = null;
        if (rawValue instanceof String) {
            strVal = (String) rawValue;
        }

        if (fieldType == Schema.DisplayType.Date && strVal != null) {
            if (String.isNotBlank(strVal)) {
                record.put(fieldApi, Date.valueOf(strVal));
            } else {
                record.put(fieldApi, null);
            }
        } else if (fieldType == Schema.DisplayType.DateTime && strVal != null) {
            if (String.isNotBlank(strVal)) {
                record.put(fieldApi, Datetime.valueOfGmt(strVal.replace('T', ' ')));
            } else {
                record.put(fieldApi, null);
            }
        } else if ((fieldType == Schema.DisplayType.Currency ||
                    fieldType == Schema.DisplayType.Double ||
                    fieldType == Schema.DisplayType.Percent) && strVal != null) {
            if (String.isNotBlank(strVal)) {
                try {
                    Decimal decVal = Decimal.valueOf(strVal);
                    record.put(fieldApi, decVal);
                } catch (Exception e) {
                    System.debug('Invalid number format for field ' + fieldApi + ': ' + strVal);
                    record.put(fieldApi, null);
                }
            } else {
                record.put(fieldApi, null);
            }
        } else if (fieldType == Schema.DisplayType.Integer && strVal != null) {
            if (String.isNotBlank(strVal)) {
                try {
                    Integer intVal = Integer.valueOf(strVal);
                    record.put(fieldApi, intVal);
                } catch (Exception e) {
                    System.debug('Invalid integer format for field ' + fieldApi + ': ' + strVal);
                    record.put(fieldApi, null);
                }
            } else {
                record.put(fieldApi, null);
            }
        } else if (fieldType == Schema.DisplayType.Boolean && rawValue != null) {
            if (rawValue instanceof Boolean) {
                record.put(fieldApi, (Boolean) rawValue);
            } else if (rawValue instanceof String) {
                String boolStr = ((String) rawValue).toLowerCase();
                record.put(fieldApi, boolStr == 'true' || boolStr == '1' || boolStr == 'yes');
            } else {
                record.put(fieldApi, false);
            }
        } else if (fieldType == Schema.DisplayType.MultiPicklist && rawValue instanceof List<Object>) {
            List<String> values = new List<String>();
            for (Object o : (List<Object>) rawValue) {
                if (o != null) values.add(String.valueOf(o));
            }
            String multiValue = String.join(values, ';');
            record.put(fieldApi, multiValue);
        } else {
            record.put(fieldApi, rawValue);
        }
    }

    @AuraEnabled
public static Id cloneQuoteWithIPQ(Id originalQuoteId, Map<String, Object> baseQuoteFields, 
                                   Map<String, Object> ipqFields, List<Id> contentDocumentIds, 
                                   Boolean isMultiSI, Boolean isDraft) {
    try {
        if (isMultiSI == null) isMultiSI = false;
        if (isDraft == null) isDraft = false;

        Quote originalQuote = [SELECT Id, IPQ_Sub_Stage__c FROM Quote WHERE Id = :originalQuoteId LIMIT 1];
        
        if (!isMultiSI) {
            originalQuote.IPQ_Sub_Stage__c = 'Proposal Revision';
            update originalQuote;
        }

        Quote newQuote = new Quote();
        
        // Copy base fields
        if (baseQuoteFields != null) {
            for (String fieldApi : baseQuoteFields.keySet()) {
                String cleanField = fieldApi.replace('Quote.', '');
                if (newQuote.getSObjectType().getDescribe().fields.getMap().containsKey(cleanField)) {
                    assignFieldValue(newQuote, cleanField, baseQuoteFields.get(fieldApi));
                }
            }
        }
        
        // Copy IPQ fields
        if (ipqFields != null) {
            for (String fieldApi : ipqFields.keySet()) {
                if (newQuote.getSObjectType().getDescribe().fields.getMap().containsKey(fieldApi)) {
                    assignFieldValue(newQuote, fieldApi, ipqFields.get(fieldApi));
                }
            }
        }

            // 🔥 REGION LOGIC NOW RUNS FOR CLONE TOO
        applyRegionBasedTechnicalOwner(newQuote, ipqFields);

            // Set sub-stage
            if(isMultiSI){
            newQuote.IPQ_Sub_Stage__c = 'Proposal Sent';
            }else if(isDraft){
            newQuote.IPQ_Sub_Stage__c = 'IPQ Draft';
            newQuote.IPQ_Submitted__c = false;
        } else {
            // Normal IPQ clone that needs approval → use temp value
            newquote.Original_Quote__c=originalQuoteId;
            newQuote.Is_Revision_Quote__c=true;
            newQuote.IPQ_Sub_Stage__c = 'IPQ Submitted';   // ← does NOT trigger approval on insert
            newQuote.IPQ_Submitted__c = false;
        }
        
        // Explicitly prevent any accidental approval on insert
        newQuote.IPQ_Approval_Submitted__c = false;

        if (String.isNotBlank(newQuote.Name)) {
            newQuote.Name = newQuote.Name + ' (Clone)';
        }
         
        insert newQuote;

        // ✅ Generate NEW IPQ number for Re-Initiation clone right after insert
        // isMultiSI = false means this is always Clone_With_IPQ_Re_Initiation path
        if (!isMultiSI) {
            Quote clonedQuote = new Quote(
                Id = newQuote.Id,
                IPQ_Number__c = generateNextIPQNumber()
            );
            update clonedQuote;
            System.debug('Generated new IPQ_Number__c for Re-Initiation clone: ' + clonedQuote.IPQ_Number__c);
        }
        
        // Clone Customization Line Items
        List<Customization_Line_Item__c> originalItems = [
            SELECT Id, Description__c, Development_Efforts__c, Documentation_Efforts__c, Name,
                   Other_Efforts__c, Proposal__c, QA_Efforts__c, Rates__c, Remarks__c,
                   Timeline__c, Additional_License__c, Onsite_Visit__c, Remote_Config__c, Notes__c,
                   Line_Item_No__c, Tech_Sales_Remarks__c, Engineering_Remarks__c
            FROM Customization_Line_Item__c 
            WHERE Quote__c = :originalQuoteId
        ];
        List<Customization_Line_Item__c> newItems = new List<Customization_Line_Item__c>();
        for (Customization_Line_Item__c item : originalItems) {
            Customization_Line_Item__c newItem = item.clone(false, true, false, false);
            newItem.Quote__c = newQuote.Id;
            newItems.add(newItem);
        }
        if (!newItems.isEmpty()) insert newItems;
        
        // Clone Quote Line Items (for both Multi SI and normal Re-Initiation clones)
            List<QuoteLineItem> originalQLIs = [
            SELECT Id, Quantity, UnitPrice, Discount, ListPrice, Product2Id, PricebookEntryId,
                   Product_Description__c, Product_Name__c, Customization_line_item_price__c,
                   Is_Cloned__c, Customization_Line_Item__c, Description, ServiceDate,
                   StartDate, EndDate, SubscriptionTerm, BillingFrequency, PeriodBoundary,OpportunityLineItemId,
                   Customization_Line_No__c, Customization_Line_Item_Ref__c
                FROM QuoteLineItem 
                WHERE QuoteId = :originalQuoteId
            ];
            List<QuoteLineItem> newQLIs = new List<QuoteLineItem>();
            for (QuoteLineItem qli : originalQLIs) {
                if (!isMultiSI && qli.Customization_Line_Item__c == true) {
                    continue;
                }
                QuoteLineItem newQLI = qli.clone(false, true, false, false);
                newQLI.QuoteId = newQuote.Id;
                newQLIs.add(newQLI);
            }
        if (!newQLIs.isEmpty()) {
            insert newQLIs;
        }
        System.debug('contentDocumentIds = ' + contentDocumentIds);
        System.debug('newQuote.Id = ' + newQuote.Id);
        System.debug('newQuote.Id = ' + newQuote.Id != null);
        if (contentDocumentIds != null && !contentDocumentIds.isEmpty()) {
                saveAttachments(newQuote.Id, contentDocumentIds);
        }
        // Clone existing attachments from original quote
            List<ContentDocumentLink> originalLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :originalQuoteId
                AND ContentDocument.Title LIKE 'IPQ_%'
                AND ContentDocument.FileType != null  // Ensure it's a file, not a folder
            ];

            if (!originalLinks.isEmpty()) {
                List<Id> existingDocIds = new List<Id>();
                for (ContentDocumentLink link : originalLinks) {
                    existingDocIds.add(link.ContentDocumentId);
                }
                cloneAttachments(newQuote.Id, existingDocIds);
            }

        if (!isMultiSI && !isDraft) {
            Quote approvalQuote = [SELECT Id, IPQ_Sub_Stage__c FROM Quote WHERE Id = :newQuote.ID LIMIT 1];
            System.debug('About to set IPQ Submitted on Quote ' + newQuote.Id + ' – current stage = ' + newQuote.IPQ_Sub_Stage__c);
            approvalQuote.IPQ_Sub_Stage__c = 'IPQ Submitted';
            update approvalQuote;
            System.debug('Final update completed – approval should have triggered');
        }
        // NEW: Enqueue approval only for real IPQ cases
        if (!isMultiSI && !isDraft) {
            System.enqueueJob(new IPQApprovalSubmissionQueueable(newQuote.Id));
        }

        // === CRITICAL CHANGE #2: Final update ONLY for real IPQ Submitted case ===
        // This fires after-update trigger → approval is submitted AFTER all line items exist
        mapQuoteLineCustomizations(newQuote.Id);
        return newQuote.Id;
        
    } catch (Exception e) {
        throw new AuraHandledException('Clone failed: ' + e.getMessage());
    }
}

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getAccountAddress(Id accountId) {
        Map<String, Object> addressMap = new Map<String, Object>();
        
        if (String.isBlank(accountId)) return addressMap;

        Account acc = [SELECT Name, BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                              ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry
                       FROM Account WHERE Id = :accountId LIMIT 1];

        addressMap.put('BillingName', acc.Name);
        addressMap.put('BillingStreet', acc.BillingStreet);
        addressMap.put('BillingCity', acc.BillingCity);
        addressMap.put('BillingState', acc.BillingState);
        addressMap.put('BillingPostalCode', acc.BillingPostalCode);
        addressMap.put('BillingCountry', acc.BillingCountry);

        addressMap.put('ShippingName', acc.Name);
        addressMap.put('ShippingStreet', acc.ShippingStreet);
        addressMap.put('ShippingCity', acc.ShippingCity);
        addressMap.put('ShippingState', acc.ShippingState);
        addressMap.put('ShippingPostalCode', acc.ShippingPostalCode);
        addressMap.put('ShippingCountry', acc.ShippingCountry);

        return addressMap;
    }
    
    public class FieldConfigWrapper {
        @AuraEnabled public String label;
        @AuraEnabled public String apiName;
        @AuraEnabled public String dataType;
        @AuraEnabled public List<ComboboxOption> options;  
        @AuraEnabled public Boolean isMultiSelect;
        @AuraEnabled public String referenceTo;
        @AuraEnabled public Decimal sequence;  
        @AuraEnabled public Boolean isRequired; 
        @AuraEnabled public String section;
        
        public FieldConfigWrapper(String l, String a, String d) {
            label    = l;
            apiName  = a;
            dataType = d;
            options  = null; // default
            sequence = null;
            isRequired = false;
            section = null;
        }
    }

    // Simple inner class for lightning-combobox options
    public class ComboboxOption {
        @AuraEnabled public String label;
        @AuraEnabled public String value;

        public ComboboxOption(String l, String v) {
            label = l;
            value = v;
        }
    }

    @AuraEnabled
public static void renameContentDocument(Id contentDocumentId, String newTitle) {
    try {
        ContentDocument doc = [
            SELECT Id, Title 
            FROM ContentDocument 
            WHERE Id = :contentDocumentId 
            LIMIT 1
        ];
        doc.Title = newTitle;
        update doc;
    } catch (Exception e) {
        throw new AuraHandledException('Failed to rename file: ' + e.getMessage());
    }
}

@AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getIPQFiles(Id recordId) {
        List<Map<String, Object>> result = new List<Map<String, Object>>();

    List<ContentDocumentLink> links = [
        SELECT ContentDocumentId,
               ContentDocument.Title,
               ContentDocument.FileType,
               ContentDocument.ContentSize,
               ContentDocument.CreatedDate
        FROM ContentDocumentLink
        WHERE LinkedEntityId = :recordId
        ORDER BY ContentDocument.CreatedDate DESC
    ];

    for (ContentDocumentLink cdl : links) {
        String title = cdl.ContentDocument.Title;

        // 🔥 FILTER ONLY IPQ FILES
        if (title != null && title.startsWith('IPQ_')) {
            result.add(new Map<String, Object>{
                'id' => cdl.ContentDocumentId,
                'title' => title,
                'fileType' => cdl.ContentDocument.FileType,
                'size' => cdl.ContentDocument.ContentSize,
                'createdDate' => cdl.ContentDocument.CreatedDate
            });
        }
    }

    return result;
}


@AuraEnabled
public static List<Map<String, Object>> getExistingIPQFiles(Id quoteId) {
    if (String.isBlank(quoteId)) {
        return new List<Map<String, Object>>();
    }

    List<Map<String, Object>> files = new List<Map<String, Object>>();

    for (ContentDocumentLink cdl : [
        SELECT ContentDocument.Id, 
               ContentDocument.Title,
               ContentDocument.FileExtension,
               ContentDocument.CreatedDate
        FROM ContentDocumentLink 
        WHERE LinkedEntityId = :quoteId 
          AND ContentDocument.Title LIKE 'IPQ_%'
        ORDER BY ContentDocument.CreatedDate DESC
    ]) {
        files.add(new Map<String, Object>{
            'ContentDocumentId' => cdl.ContentDocument.Id,
            'Title'             => cdl.ContentDocument.Title
        });
    }

    return files;
}
@AuraEnabled
public static void linkIPQAttachments(Id quoteId, List<Id> contentDocumentIds) {
    if (quoteId == null || contentDocumentIds == null || contentDocumentIds.isEmpty()) {
        return;
    }

    List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
    for (Id docId : contentDocumentIds) {
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = docId,
            LinkedEntityId = quoteId,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        linksToInsert.add(cdl);
    }

    if (!linksToInsert.isEmpty()) {
        insert linksToInsert;
    }
}

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getPricebookForNewAccount(Id accountId, Boolean isRevenuePath) {
        
        Id pbId;
        String pbName;

        if (accountId == null) {
            throw new AuraHandledException('Account Id is required');
        }
        Account acc = [SELECT Price_Book__c, Price_Book_revenue__c, Price_Book__r.Name, Price_Book_revenue__r.Name FROM Account 
            WHERE Id = :accountId LIMIT 1];

        if (isRevenuePath == true) {
            // Revenue path
            pbId = acc.Price_Book_revenue__c;
            pbName = acc.Price_Book_revenue__r?.Name;
        } else {
            // Sales path
            pbId = acc.Price_Book__c;
            pbName = acc.Price_Book__r?.Name;
        }

        return new Map<String, Object>{
            'Pricebook2Id' => pbId,
            'PricebookName' => pbName
        };
    }

    @AuraEnabled
public static Id cloneQuoteWithIPQSaleMultiSI(Id originalQuoteId, Map<String, Object> baseQuoteFields, 
                                   Map<String, Object> ipqFields, List<Id> contentDocumentIds, 
                                   Boolean isMultiSI, Boolean isDraft,List<Map<String, Object>> adjustedLineItems) {
    try {
        if (isMultiSI == null) isMultiSI = false;
        if (isDraft == null) isDraft = false;

        Quote originalQuote = [SELECT Id, IPQ_Sub_Stage__c, IPQ_Number__c FROM Quote WHERE Id = :originalQuoteId LIMIT 1];
        
        if (!isMultiSI) {
            originalQuote.IPQ_Sub_Stage__c = 'Proposal Revision';
            update originalQuote;
        }

        Quote newQuote = new Quote();
        // Copy base fields
        if (baseQuoteFields != null) {
            for (String fieldApi : baseQuoteFields.keySet()) {
                String cleanField = fieldApi.replace('Quote.', '');
                if (newQuote.getSObjectType().getDescribe().fields.getMap().containsKey(cleanField)) {
                    IPQDynamicFieldController.assignFieldValue(newQuote, cleanField, baseQuoteFields.get(fieldApi));
                }
            }
        }
        // Copy IPQ fields
        if (ipqFields != null) {
            for (String fieldApi : ipqFields.keySet()) {
                if (newQuote.getSObjectType().getDescribe().fields.getMap().containsKey(fieldApi)) {
                    IPQDynamicFieldController.assignFieldValue(newQuote, fieldApi, ipqFields.get(fieldApi));
                }
            }
        }
        // ✅ CRITICAL: Explicitly carry IPQ number AFTER all field copying
        // This runs last so nothing overwrites it
        // Trigger sees it populated → skips generation → number preserved
        if (String.isNotBlank(originalQuote.IPQ_Number__c)) {
            newQuote.IPQ_Number__c = originalQuote.IPQ_Number__c;
            System.debug('Preserving IPQ_Number__c on clone: ' + originalQuote.IPQ_Number__c);
        }
            // 🔥 REGION LOGIC NOW RUNS FOR CLONE TOO
        IPQDynamicFieldController.applyRegionBasedTechnicalOwner(newQuote, ipqFields);

            // Set sub-stage
            if(isMultiSI){
            newQuote.IPQ_Sub_Stage__c = 'Proposal Sent';
            }else if(isDraft){
            newQuote.IPQ_Sub_Stage__c = 'IPQ Draft';
            newQuote.IPQ_Submitted__c = false;
        } else {
            // Normal IPQ clone that needs approval → use temp value
            newquote.Original_Quote__c=originalQuoteId;
            newQuote.Is_Revision_Quote__c=true;
            newQuote.IPQ_Sub_Stage__c = 'IPQ Submitted';   // ← does NOT trigger approval on insert
            newQuote.IPQ_Submitted__c = false;
        }
        
        // Explicitly prevent any accidental approval on insert
        //newQuote.IPQ_Approval_Submitted__c = false;

        if (String.isNotBlank(newQuote.Name)) {
            newQuote.Name = newQuote.Name + ' (Clone)';
        }
        System.debug('NEw quote notes==>'+newQuote.Notes__c);
        insert newQuote;
        
        List<Customization_Line_Item__c> originalItems = [
                SELECT Id, Name, Proposal__c, Quote__c, 
                       Description__c, Development_Efforts__c, 
                       Documentation_Efforts__c, QA_Efforts__c, 
                       Other_Efforts__c, Total_Efforts__c,
                       Rates__c, Total__c, Remarks__c,
                       Timeline__c, Additional_License__c,Converted__c, 
                       Onsite_Visit__c, Remote_Config__c, Notes__c,
                       Line_Item_No__c, Tech_Sales_Remarks__c, Engineering_Remarks__c
            FROM Customization_Line_Item__c 
            WHERE Quote__c = :originalQuoteId
        ];
        List<Customization_Line_Item__c> newItems = new List<Customization_Line_Item__c>();
        for (Customization_Line_Item__c item : originalItems) {
            Customization_Line_Item__c newItem = item.clone(false, true, false, false);
            newItem.Quote__c = newQuote.Id;
            newItems.add(newItem);
        }
        if (!newItems.isEmpty()) insert newItems;
        
            // Clone Quote Line Items for Multi SI
        if (isMultiSI) {
            List<QuoteLineItem> originalQLIs = [
                SELECT Id, Quantity, UnitPrice, Discount, ListPrice, Product2Id, PricebookEntryId,Product_Description__c,Product_Name__c,
                Customization_line_item_price__c,Is_Cloned__c,Customization_Line_Item__c,SortOrder,OpportunityLineItemId,
                Customization_Line_No__c, Customization_Line_Item_Ref__c
                FROM QuoteLineItem 
                WHERE QuoteId = :originalQuoteId
            ];
            List<QuoteLineItem> newQLIs = new List<QuoteLineItem>();
            for (QuoteLineItem qli : originalQLIs) {
                QuoteLineItem newQLI = qli.clone(false, true, false, false);
                newQLI.QuoteId = newQuote.Id;
                newQLIs.add(newQLI);
            }
            if (!newQLIs.isEmpty()) insert newQLIs;
        }
        System.debug('contentDocumentIds = ' + contentDocumentIds);
        System.debug('newQuote.Id = ' + newQuote.Id);
        System.debug('newQuote.Id = ' + newQuote.Id != null);
        if (contentDocumentIds != null && !contentDocumentIds.isEmpty()) {
            if (newQuote.Id != null) {
                // Clone existing IPQ_ prefixed files → just link (no rename)
                IPQDynamicFieldController.linkIPQAttachments(newQuote.Id, contentDocumentIds);
            } else {
                // Normal upload flow (keeps existing rename behavior)
                IPQDynamicFieldController.saveAttachments(newQuote.Id, contentDocumentIds);
            }
        }

        if (!isMultiSI && !isDraft) {
            Quote approvalQuote = [SELECT Id, IPQ_Sub_Stage__c FROM Quote WHERE Id = :newQuote.ID LIMIT 1];
            System.debug('About to set IPQ Submitted on Quote ' + newQuote.Id + ' – current stage = ' + newQuote.IPQ_Sub_Stage__c);
            approvalQuote.IPQ_Sub_Stage__c = 'IPQ Submitted';
            update approvalQuote;
            System.debug('Final update completed – approval should have triggered');
        }
        // NEW: Enqueue approval only for real IPQ cases
        if (!isMultiSI && !isDraft) {
            System.enqueueJob(new IPQApprovalSubmissionQueueable(newQuote.Id));
        }

        // === CRITICAL CHANGE #2: Final update ONLY for real IPQ Submitted case ===
        // This fires after-update trigger → approval is submitted AFTER all line items exist
        
        mapQuoteLineCustomizations(newQuote.Id);
        return newQuote.Id;
        
    } catch (Exception e) {
        throw new AuraHandledException('Clone failed: ' + e.getMessage());
    }
}

@AuraEnabled
public static List<Map<String, Object>> getAdjustedQuoteLineItemsForClone(
    Id originalQuoteId, 
    Id newPricebookId, 
    String currencyCode
) {
    if (originalQuoteId == null || newPricebookId == null || String.isBlank(currencyCode)) {
        throw new AuraHandledException('Original Quote Id, New Pricebook Id, and Currency Code are required');
    }

    // Hardcoded Customization / ASC Product IDs
    Set<Id> customizationProductIds = new Set<Id>{
        '01tAq00000FG8vKIAT',  // ASC Customization Product
        '01tAq00000FG8vJIAT'   // Customization Product
    };

    // Fetch old QuoteLineItems
    List<QuoteLineItem> oldQLIs = [
        SELECT Id, Product2Id, Quantity, UnitPrice, Discount, StartDate, EndDate, 
               SubscriptionTerm, BillingFrequency, PeriodBoundary,SortOrder,
               Product_Name__c, Product_Description__c, Description, ServiceDate,OpportunityLineItemId,
               Customization_Line_No__c
        FROM QuoteLineItem 
        WHERE QuoteId = :originalQuoteId 
        ORDER BY SortOrder ASC
    ];

    if (oldQLIs.isEmpty()) {
        return new List<Map<String, Object>>();
    }

    // Fetch new List Prices from the NEW pricebook
    Map<Id, Decimal> productToNewListPrice = new Map<Id, Decimal>();
    Set<Id> productIds = new Set<Id>();
    for (QuoteLineItem qli : oldQLIs) {
        productIds.add(qli.Product2Id);
    }

    for (PricebookEntry pbe : [
        SELECT Product2Id, UnitPrice 
        FROM PricebookEntry 
        WHERE Pricebook2Id = :newPricebookId 
          AND Product2Id IN :productIds 
          AND CurrencyIsoCode = :currencyCode 
          AND IsActive = true
    ]) {
        productToNewListPrice.put(pbe.Product2Id, pbe.UnitPrice);
    }

    // Build adjusted line items
    List<Map<String, Object>> result = new List<Map<String, Object>>();

    for (QuoteLineItem qli : oldQLIs) {
        Boolean isCustomization = customizationProductIds.contains(qli.Product2Id);

        Map<String, Object> m = new Map<String, Object>{
            'Id'                     => qli.Id,
            'Product2Id'             => qli.Product2Id,
            'Quantity'               => qli.Quantity,
            'Discount'               => qli.Discount,
            'StartDate'              => qli.StartDate,
            'EndDate'                => qli.EndDate,
            'SubscriptionTerm'       => qli.SubscriptionTerm,
            'BillingFrequency'       => qli.BillingFrequency,
            'PeriodBoundary'         => qli.PeriodBoundary,
            'Product_Name__c'        => qli.Product_Name__c,
            'Product_Description__c' => qli.Product_Description__c,
            'Customization_Line_No__c' => qli.Customization_Line_No__c
        };

        if (isCustomization) {
            // Keep original UnitPrice for customization/ASC products
            m.put('UnitPrice', qli.UnitPrice);
            System.debug('Preserving original UnitPrice for customization product: ' + qli.Product2Id);
        } else {
            // Use new List Price for normal products
            Decimal newListPrice = productToNewListPrice.get(qli.Product2Id);
            if (newListPrice != null) {
                m.put('UnitPrice', newListPrice);
                System.debug('Updated UnitPrice from new pricebook for product ' + qli.Product2Id + ' → ' + newListPrice);
            } else {
                m.put('UnitPrice', qli.UnitPrice); // fallback
                System.debug('Warning: No price in new PB for product ' + qli.Product2Id);
            }
        }

        result.add(m);
    }

    return result;
}

/**
 * Generates the next sequential IPQ number.
 * Format: IPQ-00262 (5-digit zero-padded)
 * Reads MAX from existing records to find the next value.
 */
private static String generateNextIPQNumber() {
    Integer nextNumber = 1;

    List<Quote> existing = [
        SELECT IPQ_Number__c
        FROM Quote
        WHERE IPQ_Number__c LIKE 'IPQ-%'
        ORDER BY IPQ_Number__c DESC
        LIMIT 1
    ];

    if (!existing.isEmpty() && String.isNotBlank(existing[0].IPQ_Number__c)) {
        try {
            nextNumber = Integer.valueOf(
                existing[0].IPQ_Number__c.replace('IPQ-', '')
            ) + 1;
        } catch (Exception e) {
            System.debug('Could not parse last IPQ number: ' + e.getMessage());
            nextNumber = 1;
        }
    }

    return 'IPQ-' + String.valueOf(nextNumber).leftPad(5, '0');
}

    public static void mapQuoteLineCustomizations(Id quoteId) {
        if (quoteId == null) return;

        // 1. Query all CLIs on the quote
        List<Customization_Line_Item__c> clis = [
            SELECT Id, Line_Item_No__c
            FROM Customization_Line_Item__c
            WHERE Quote__c = :quoteId
              AND Line_Item_No__c != null
        ];

        if (clis.isEmpty()) return;

        // Map Line_Item_No__c => CLI Id
        Map<String, Id> lineNoToCliId = new Map<String, Id>();
        for (Customization_Line_Item__c cli : clis) {
            lineNoToCliId.put(cli.Line_Item_No__c, cli.Id);
        }

        // 2. Query all QLIs on the quote
        List<QuoteLineItem> qlis = [
            SELECT Id, Customization_Line_No__c, Customization_Line_Item_Ref__c
            FROM QuoteLineItem
            WHERE QuoteId = :quoteId
              AND Customization_Line_No__c != null
        ];

        if (qlis.isEmpty()) return;

        List<QuoteLineItem> qlisToUpdate = new List<QuoteLineItem>();
        for (QuoteLineItem qli : qlis) {
            Id matchingCliId = lineNoToCliId.get(qli.Customization_Line_No__c);
            if (matchingCliId != null && qli.Customization_Line_Item_Ref__c != matchingCliId) {
                qli.Customization_Line_Item_Ref__c = matchingCliId;
                qlisToUpdate.add(qli);
            }
        }

        if (!qlisToUpdate.isEmpty()) {
            update qlisToUpdate;
        }
    }
}