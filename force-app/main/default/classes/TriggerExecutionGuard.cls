/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : TriggerExecutionGuard
 * Author          : Khuman singh bhadoriya 
 * Created Date    : Feb 27, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 27, 2026
 * Description     : can be used to stop recursion inside the trigger
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 27, 2026  │ Khuman singh   │ 1.1.1
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class TriggerExecutionGuard {
    private static Set<String> executedKeys = new Set<String>();

    public static Boolean shouldRun(String key) {
        if (executedKeys.contains(key)) {
            return false;
        }
        executedKeys.add(key);
        return true;
    }

    public static void reset() {
        executedKeys.clear();
    }
}