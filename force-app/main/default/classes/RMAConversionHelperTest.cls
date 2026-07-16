@isTest
private class RMAConversionHelperTest {
    @isTest
    static void testConversionWithCase() {
        // Create Case
        Case c = new Case(Subject = 'Test RMA Case', Status = 'New');
        insert c;

        // Create Staging record
        RMA_Staging_Detail__c staging = new RMA_Staging_Detail__c(
            RMA_ID__c = 'ST-RMA-001',
            Site_ID__c = 'ACCAN',
            Customer_ID__c = 'CID-100',
            Device_Serial_Number__c = 'SN-100',
            Type__c = 'Repair',
            Status__c = 'Open'
        );
        insert staging;

        // Create Line item linked to staging
        RMA_Line_Item__c line = new RMA_Line_Item__c(
            RMA_Staging_Detail__c = staging.Id,
            Line_Number__c = 1
        );
        insert line;

        RMAConversionHelper.ConvertRequest req = new RMAConversionHelper.ConvertRequest();
        req.stagingId = staging.Id;
        req.caseId = c.Id;

        Test.startTest();
        List<RMAConversionHelper.ConvertResult> results = RMAConversionHelper.convertWithCase(new List<RMAConversionHelper.ConvertRequest>{req});
        Test.stopTest();

        System.assertNotEquals(null, results);
        System.assertEquals(1, results.size());
        System.assertEquals(true, results[0].isSuccess);
        
        Id newDeviceId = results[0].newDeviceId;
        
        // Verify Staging record is deleted
        List<RMA_Staging_Detail__c> stagingList = [SELECT Id FROM RMA_Staging_Detail__c WHERE Id = :staging.Id];
        System.assertEquals(0, stagingList.size());

        // Verify Device Detail record is created
        RMA_Device_Detail__c device = [SELECT Id, RMA_ID__c, Case__c, Source__c FROM RMA_Device_Detail__c WHERE Id = :newDeviceId];
        System.assertEquals('ST-RMA-001', device.RMA_ID__c);
        System.assertEquals(c.Id, device.Case__c);
        System.assertEquals('ERP', device.Source__c);

        // Verify Line item is reparented
        RMA_Line_Item__c updatedLine = [SELECT Id, RMA_Device_Detail__c, RMA_Staging_Detail__c FROM RMA_Line_Item__c WHERE Id = :line.Id];
        System.assertEquals(newDeviceId, updatedLine.RMA_Device_Detail__c);
        System.assertEquals(null, updatedLine.RMA_Staging_Detail__c);
    }

    @isTest
    static void testConversionEmptyRequests() {
        Test.startTest();
        List<RMAConversionHelper.ConvertResult> results = RMAConversionHelper.convertWithCase(null);
        System.assertEquals(1, results.size());
        System.assertEquals(false, results[0].isSuccess);
        Test.stopTest();
    }
}