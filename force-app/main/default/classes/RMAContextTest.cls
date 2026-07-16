@isTest
private class RMAContextTest {
    @isTest
    static void testBypassFlag() {
        Test.startTest();
        RMAContext.bypassCaseRMASync = true;
        System.assertEquals(true, RMAContext.bypassCaseRMASync);
        RMAContext.bypassCaseRMASync = false;
        System.assertEquals(false, RMAContext.bypassCaseRMASync);
        Test.stopTest();
    }
}