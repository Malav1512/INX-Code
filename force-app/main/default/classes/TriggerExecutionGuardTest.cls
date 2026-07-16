@isTest
private class TriggerExecutionGuardTest {

    @isTest
    static void testShouldRunAndReset() {

        String key = 'CASE_BEFORE_UPDATE';
        Boolean firstRun = TriggerExecutionGuard.shouldRun(key);
        System.assertEquals(true, firstRun, 'First execution should return true');
        Boolean secondRun = TriggerExecutionGuard.shouldRun(key);
        System.assertEquals(false, secondRun, 'Second execution should return false');
        TriggerExecutionGuard.reset();
        Boolean afterResetRun = TriggerExecutionGuard.shouldRun(key);
        System.assertEquals(true, afterResetRun, 'After reset execution should return true');
    }
}