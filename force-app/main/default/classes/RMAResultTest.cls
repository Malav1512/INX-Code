@isTest
private class RMAResultTest {
    @isTest
    static void testSuccessFactory() {
        String testRmaId = 'ERP-RMA-001';
        Id dummyRecordId = '001000000000000AAA';

        Test.startTest();
        RMAResult result = RMAResult.success(testRmaId, dummyRecordId);
        Test.stopTest();

        System.assertEquals(true, result.success);
        System.assertEquals(testRmaId, result.rmaId);
        System.assertEquals(String.valueOf(dummyRecordId), result.recordId);
        System.assertEquals(null, result.errorMessage);
    }

    @isTest
    static void testFailureFactory() {
        String testError = 'Integration callout failed';

        Test.startTest();
        RMAResult result = RMAResult.failure(testError);
        Test.stopTest();

        System.assertEquals(false, result.success);
        System.assertEquals(null, result.rmaId);
        System.assertEquals(null, result.recordId);
        System.assertEquals(testError, result.errorMessage);
    }
}