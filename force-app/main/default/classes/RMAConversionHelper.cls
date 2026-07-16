public with sharing class RMAConversionHelper {
    
    @InvocableMethod(label='Convert Staging with Case' category='RMA')
    public static List<ConvertResult> convertWithCase(List<ConvertRequest> requests) {
        List<ConvertResult> results = new List<ConvertResult>();
        ConvertResult res = new ConvertResult();
        
        if (requests == null || requests.isEmpty()) {
            res.isSuccess = false;
            res.errorMessage = 'No conversion request provided.';
            results.add(res);
            return results;
        }
        
        ConvertRequest req = requests[0];
        Savepoint sp = Database.setSavepoint();
        
        try {
            // 1. Update Case on Staging
            RMA_Staging_Detail__c staging = [SELECT Id, Case__c FROM RMA_Staging_Detail__c WHERE Id = :req.stagingId LIMIT 1];
            staging.Case__c = req.caseId;
            update staging;

            // 2. Run conversion (Passing both IDs so we can link them)
            Id newDeviceId = convertToDeviceDetail(req.stagingId);
            
            res.newDeviceId = newDeviceId;
            res.isSuccess = true;
        } catch (Exception ex) {
            Database.rollback(sp);
            res.isSuccess = false;
            
            String msg = ex.getMessage();
            if (ex instanceof DmlException) {
                msg = ((DmlException)ex).getDmlMessage(0);
            }
            res.errorMessage = msg;
        }
        
        results.add(res);
        return results;
    }

    public static Id convertToDeviceDetail(Id stagingId) {
        RMA_Staging_Detail__c s = [SELECT Id, RMA_ID__c, Site_ID__c, Customer_ID__c, 
                                   Original_SO_Number__c, New_Order__c, New_Customer_ID__c, 
                                   Type__c, Status__c, Device_Serial_Number__c, Contact_Name__c, 
                                   Contact_Mobile__c, Contact_Email__c, Under_Warranty__c, 
                                   Ship_From_Original_Order__c, Return_To_Original_Order__c, 
                                   Ship_Before_Return_Receipt__c, Use_Quote_Pricing__c, 
                                   Case__c FROM RMA_Staging_Detail__c WHERE Id = :stagingId];

        RMA_Device_Detail__c r = new RMA_Device_Detail__c();
        r.RMA_ID__c = s.RMA_ID__c;
        r.Site_ID__c = s.Site_ID__c;
        r.Customer_ID__c = s.Customer_ID__c;
        r.Original_SO_Number__c = s.Original_SO_Number__c;
        r.New_Order__c = s.New_Order__c;
        r.New_Customer_ID__c = s.New_Customer_ID__c;
        r.Type__c = s.Type__c;
        r.Status__c = s.Status__c;
        r.Device_Serial_Number__c = s.Device_Serial_Number__c;
        r.Contact_Name__c = s.Contact_Name__c;
        r.Contact_Mobile__c = s.Contact_Mobile__c;
        r.Contact_Email__c = s.Contact_Email__c;
        r.Under_Warranty__c = s.Under_Warranty__c;
        r.Ship_From_Original_Order__c = s.Ship_From_Original_Order__c;
        r.Return_To_Original_Order__c = s.Return_To_Original_Order__c;
        r.Ship_Before_Return_Receipt__c = s.Ship_Before_Return_Receipt__c;
        r.Use_Quote_Pricing__c = s.Use_Quote_Pricing__c;
        r.Case__c = s.Case__c;
        r.Source__c = 'ERP';
        
        insert r;

        // FIX: Pass the OLD Staging ID and the NEW Device ID to reparent lines
        moveLineItems(s.Id, r.Id);

        delete s;
        return r.Id;
    }

    private static void moveLineItems(Id oldStagingId, Id newDeviceId) {
        List<RMA_Line_Item__c> linesToUpdate = new List<RMA_Line_Item__c>();
        
        // Query using the OLD Staging ID
        List<RMA_Line_Item__c> existingLines = [SELECT Id FROM RMA_Line_Item__c 
                                                WHERE RMA_Staging_Detail__c = :oldStagingId];

        for (RMA_Line_Item__c line : existingLines) {
           line.RMA_Device_Detail__c = newDeviceId;
           line.RMA_Staging_Detail__c = null; 
           linesToUpdate.add(line);
        }

        if (!linesToUpdate.isEmpty()) {
            update linesToUpdate;
        }
    }

    public class ConvertRequest {
        @InvocableVariable(label='Staging Record Id' required=true) public Id stagingId;
        @InvocableVariable(label='Selected Case Id' required=true) public Id caseId;
    }

    public class ConvertResult {
        @InvocableVariable(label='New Device Detail Id') public Id newDeviceId;
        @InvocableVariable(label='Is Success') public Boolean isSuccess;
        @InvocableVariable(label='Error Message') public String errorMessage;
    }
}