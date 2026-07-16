/**
 * @description Apex controller for IPQ field display with lookup name resolution.
 *              Fetches active metadata fields and Quote values.
 *              Only returns data for IPQ Approval Process.
 */
public with sharing class IPQFieldConfigController {

    /**
     * Wrapper for field label, value, and display properties
     */
    public class FieldData {
        @AuraEnabled public String label;
        @AuraEnabled public String apiName; 
        @AuraEnabled public String value;
        @AuraEnabled public String datatype;
        @AuraEnabled public String recordId;  // For lookup fields to enable navigation
    }

    /**
     * Result wrapper including visibility flag
     */
    public class IPQDisplayResult {
        @AuraEnabled public Boolean isVisible;
        @AuraEnabled public List<FieldData> fields;
    }

    /**
     * Gets IPQ fields with values - only if approval process is "IPQ Approval Process"
     */
    @AuraEnabled(cacheable=true)
    public static IPQDisplayResult getIPQFields(Id recordId) {
        IPQDisplayResult result = new IPQDisplayResult();
        result.isVisible = false;
        result.fields = new List<FieldData>();
        System.debug('Record ID :' + recordId);

        if (recordId == null) {
            return result;
        }

        // Step 1: Check if this is the IPQ Approval Process
        if (!isIPQApprovalProcess(recordId)) {
            System.debug('Not IPQ Approval Process - hiding component');
            return result;
        }

        result.isVisible = true;

        // Step 2: Get Quote Id
        Id quoteId = getQuoteId(recordId);
        if (quoteId == null) {
            return result;
        }

        // Step 3: Get active metadata
        List<IPQ_Field_Config__mdt> configs = [
            SELECT Label, Api__c, Datatype__c, Sequence__c
            FROM IPQ_Field_Config__mdt
            WHERE IsActive__c = true
            ORDER BY Sequence__c ASC
        ];

        if (configs.isEmpty()) {
            return result;
        }

        // Step 4: Build field list and query Quote with relationship fields
        Set<String> fieldApis = new Set<String>{'Id'};
        Map<String, String> lookupNameFields = new Map<String, String>();
        
        for (IPQ_Field_Config__mdt c : configs) {
            if (String.isNotBlank(c.Api__c)) {
                fieldApis.add(c.Api__c);
                
                // For lookup fields, also query the Name field
                String datatype = c.Datatype__c != null ? c.Datatype__c.toLowerCase() : '';
                if (datatype == 'lookup' || datatype == 'reference' || datatype == 'user') {
                    String relationshipName = getRelationshipName(c.Api__c);
                    if (relationshipName != null) {
                        fieldApis.add(relationshipName + '.Name');
                        lookupNameFields.put(c.Api__c, relationshipName + '.Name');
                    }
                }
            }
        }

        String soql = 'SELECT ' + String.join(new List<String>(fieldApis), ', ') + 
                      ' FROM Quote WHERE Id = :quoteId LIMIT 1';

        System.debug('SOQL: ' + soql);

        Quote q;
        try {
            List<Quote> quotes = Database.query(soql);
            if (!quotes.isEmpty()) {
                q = quotes[0];
            }
        } catch (Exception ex) {
            System.debug('Error querying Quote: ' + ex.getMessage());
            return result;
        }

        if (q == null) {
            return result;
        }

        // Step 5: Build field list with proper formatting
        for (IPQ_Field_Config__mdt c : configs) {
            FieldData fd = new FieldData();
            fd.label = c.Label;
            fd.datatype = c.Datatype__c != null ? c.Datatype__c.toLowerCase() : 'text';
            fd.apiName = c.Api__c;
            try {
                Object val = q.get(c.Api__c);
                
                // Handle lookup/reference fields - get the Name
                if ((fd.datatype == 'lookup' || fd.datatype == 'reference' || fd.datatype == 'user') && val != null) {
                    fd.recordId = String.valueOf(val);  // Store the ID for navigation
                    
                    // Get the Name from the relationship
                    String relationshipName = getRelationshipName(c.Api__c);
                    if (relationshipName != null) {
                        try {
                            SObject relatedRecord = q.getSObject(relationshipName);
                            if (relatedRecord != null) {
                                fd.value = String.valueOf(relatedRecord.get('Name'));
                            } else {
                                fd.value = '';
                            }
                        } catch (Exception ex) {
                            fd.value = String.valueOf(val);
                        }
                    } else {
                        fd.value = String.valueOf(val);
                    }
                }
                // Handle date fields
                else if (fd.datatype == 'date' && val != null) {
                    Date d = (Date) val;
                    fd.value = String.valueOf(d.day()).leftPad(2, '0') + '/' + 
                               String.valueOf(d.month()).leftPad(2, '0') + '/' + 
                               String.valueOf(Math.mod(d.year(), 100)).leftPad(2, '0');
                }
                // Handle datetime fields
                else if (fd.datatype == 'datetime' && val != null) {
                    Datetime dt = (Datetime) val;
                    fd.value = String.valueOf(dt.day()).leftPad(2, '0') + '/' + 
                               String.valueOf(dt.month()).leftPad(2, '0') + '/' + 
                               String.valueOf(Math.mod(dt.year(), 100)).leftPad(2, '0') + ' ' +
                               dt.format('HH:mm');
                }
                // Handle boolean fields
                else if (fd.datatype == 'boolean' || fd.datatype == 'checkbox') {
                    fd.value = val != null && (Boolean) val ? 'Yes' : 'No';
                }
                // Handle currency fields
                else if (fd.datatype == 'currency' && val != null) {
                    Decimal d = (Decimal) val;
                    fd.value = d.setScale(2).format();
                }
                // Handle percent fields
                else if (fd.datatype == 'percent' && val != null) {
                    Decimal d = (Decimal) val;
                    fd.value = d.setScale(2).format() + '%';
                }
                // Default: convert to string
                else {
                    fd.value = val != null ? String.valueOf(val) : '';
                }
            } catch (Exception ex) {
                fd.value = '';
                System.debug('Error getting field ' + c.Api__c + ': ' + ex.getMessage());
            }
            
            result.fields.add(fd);
        }

        return result;
    }

    /**
     * Get relationship name from field API name (e.g., AccountId -> Account)
     */
    private static String getRelationshipName(String fieldApiName) {
        if (String.isBlank(fieldApiName)) return null;
        
        // Standard lookup fields ending with 'Id'
        if (fieldApiName.endsWith('Id')) {
            return fieldApiName.removeEnd('Id');
        }
        // Custom lookup fields ending with '__c'
        if (fieldApiName.endsWith('__c')) {
            return fieldApiName.replace('__c', '__r');
        }
        return null;
    }

    /**
     * Check if the approval process is "IPQ Approval Process"
     */
    /**
     * Check if the approval process is "IPQ Approval Process"
     */
    private static Boolean isIPQApprovalProcess(Id recordId) {
        if (recordId == null) return false;
        
        String sobjectType = recordId.getSObjectType().getDescribe().getName();
        System.debug('Object Type : ' + sobjectType);
        String processName = '';

        try {
            if (sobjectType == 'ProcessInstanceWorkitem') {
                ProcessInstanceWorkitem workItem = [
                    SELECT ProcessInstance.ProcessDefinition.Name
                    FROM ProcessInstanceWorkitem
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                processName = workItem.ProcessInstance.ProcessDefinition.Name;
            } 
            else if (sobjectType == 'ProcessInstanceStep') {
                ProcessInstanceStep step = [
                    SELECT ProcessInstance.ProcessDefinition.Name
                    FROM ProcessInstanceStep 
                    WHERE Id = :recordId 
                    LIMIT 1
                ];
                processName = step.ProcessInstance.ProcessDefinition.Name;
            }

            System.debug('Approval Process Name: ' + processName);
            return processName == 'IPQ Approval Process';

        } catch (Exception ex) {
            System.debug('Error checking approval process: ' + ex.getMessage());
            return false;
        }
    }

    /**
     * Get Quote Id from ProcessInstanceWorkitem or ProcessInstanceStep
     */
    private static Id getQuoteId(Id recordId) {
        if (recordId == null) return null;

        String sobjectType = recordId.getSObjectType().getDescribe().getName();
        System.debug('Object Type : ' + sobjectType);
        Id targetId = null;

        try {
            if (sobjectType == 'ProcessInstanceWorkitem') {
                ProcessInstanceWorkitem workItem = [
                    SELECT ProcessInstance.TargetObjectId
                    FROM ProcessInstanceWorkitem
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                targetId = workItem.ProcessInstance.TargetObjectId;
            } 
            else if (sobjectType == 'ProcessInstanceStep') {
                ProcessInstanceStep step = [
                    SELECT ProcessInstance.TargetObjectId
                    FROM ProcessInstanceStep
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                targetId = step.ProcessInstance.TargetObjectId;
            }
            
            System.debug('Target Id: ' + targetId);
            if (targetId != null && targetId.getSObjectType().getDescribe().getName() == 'Quote') {
                return targetId;
            }
        } catch (Exception ex) {
            System.debug('Error getting Quote Id: ' + ex.getMessage());
        }
        return null;
    }
}