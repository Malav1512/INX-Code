@isTest
public class TextUtilsAndFormatterTest {

    // ==========================================
    // TextUtils Tests
    // ==========================================

    @isTest
    static void testToHtml_NullText() {
        String result = TextUtils.toHtml(null);
        System.assertEquals('', result, 'Null input should return empty string');
    }

    @isTest
    static void testToHtml_BlankText() {
        String result = TextUtils.toHtml('   ');
        System.assertEquals('', result, 'Blank input should return empty string');
    }

    @isTest
    static void testToHtml_NoLineBreaks() {
        String result = TextUtils.toHtml('Hello World');
        System.assertEquals('Hello World', result, 'Plain text should remain unchanged');
    }

    @isTest
    static void testToHtml_UnixLineBreak() {
        // \n only (Unix style)
        String result = TextUtils.toHtml('Line1\nLine2');
        System.assertEquals('Line1<br/>Line2', result, 'Unix newline should be replaced with <br/>');
    }

    @isTest
    static void testToHtml_WindowsLineBreak() {
        // \r\n (Windows style)
        String result = TextUtils.toHtml('Line1\r\nLine2');
        System.assertEquals('Line1<br/>Line2', result, 'Windows newline should be replaced with <br/>');
    }

    @isTest
    static void testToHtml_CarriageReturnOnly() {
        // \r only (old Mac style)
        String result = TextUtils.toHtml('Line1\rLine2');
        System.assertEquals('Line1<br/>Line2', result, 'Carriage return should be replaced with <br/>');
    }

    @isTest
    static void testToHtml_MultipleLineBreaks() {
        String result = TextUtils.toHtml('Line1\nLine2\nLine3');
        System.assertEquals('Line1<br/>Line2<br/>Line3', result, 'Multiple newlines should all be replaced');
    }

    @isTest
    static void testToHtml_MixedLineBreaks() {
        // Mix of \r\n and \n
        String result = TextUtils.toHtml('Line1\r\nLine2\nLine3');
        System.assertEquals('Line1<br/>Line2<br/>Line3', result, 'Mixed newlines should all be replaced');
    }

    @isTest
    static void testToHtml_EmptyString() {
        String result = TextUtils.toHtml('');
        System.assertEquals('', result, 'Empty string should return empty string');
    }

    @isTest
    static void testToHtml_MultipleWindowsLineBreaks() {
        String result = TextUtils.toHtml('Line1\r\nLine2\r\nLine3');
        System.assertEquals('Line1<br/>Line2<br/>Line3', result, 'Multiple Windows newlines should all be replaced');
    }

    // ==========================================
    // TextFormatterController Tests
    // ==========================================

    @isTest
    static void testController_NullRawText() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = null;
        System.assertEquals('', ctrl.formattedText, 'Null rawText should return empty string');
    }

    @isTest
    static void testController_BlankRawText() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = '   ';
        System.assertEquals('', ctrl.formattedText, 'Blank rawText should return empty string');
    }

    @isTest
    static void testController_PlainText() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = 'Hello World';
        System.assertEquals('Hello World', ctrl.formattedText, 'Plain text should remain unchanged');
    }

    @isTest
    static void testController_WithUnixLineBreak() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = 'Line1\nLine2';
        System.assertEquals('Line1<br/>Line2', ctrl.formattedText, 'Unix newline should be replaced with <br/>');
    }

    @isTest
    static void testController_WithWindowsLineBreak() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = 'Line1\r\nLine2';
        System.assertEquals('Line1<br/>Line2', ctrl.formattedText, 'Windows newline should be replaced with <br/>');
    }

    @isTest
    static void testController_WithMultipleLineBreaks() {
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = 'Line1\nLine2\nLine3\nLine4';
        System.assertEquals('Line1<br/>Line2<br/>Line3<br/>Line4', ctrl.formattedText, 'All newlines should be replaced');
    }

    @isTest
    static void testController_FormattedTextCallsTextUtils() {
        // Verify controller delegates correctly to TextUtils
        TextFormatterController ctrl = new TextFormatterController();
        ctrl.rawText = 'Test\r\nValue';
        String expected = TextUtils.toHtml('Test\r\nValue');
        System.assertEquals(expected, ctrl.formattedText, 'Controller should return same result as TextUtils.toHtml');
    }
}