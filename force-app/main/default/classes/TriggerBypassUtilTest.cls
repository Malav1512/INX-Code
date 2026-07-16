@IsTest
public class TriggerBypassUtilTest {
    @IsTest
    static void testTriggerBypassFlags() {
        // Initial state checks
        System.assertEquals(false, TriggerBypassUtil.bypassQuoteTrigger, 'bypassQuoteTrigger should be false by default');
        System.assertEquals(false, TriggerBypassUtil.bypassQLITrigger, 'bypassQLITrigger should be false by default');
        System.assertEquals(false, TriggerBypassUtil.bypassServerLMSSync, 'bypassServerLMSSync should be false by default');
        
        // Modify state
        TriggerBypassUtil.bypassQuoteTrigger = true;
        TriggerBypassUtil.bypassQLITrigger = true;
        TriggerBypassUtil.bypassServerLMSSync = true;
        
        // Verify modified state
        System.assertEquals(true, TriggerBypassUtil.bypassQuoteTrigger, 'bypassQuoteTrigger should be true after modification');
        System.assertEquals(true, TriggerBypassUtil.bypassQLITrigger, 'bypassQLITrigger should be true after modification');
        System.assertEquals(true, TriggerBypassUtil.bypassServerLMSSync, 'bypassServerLMSSync should be true after modification');
    }
}