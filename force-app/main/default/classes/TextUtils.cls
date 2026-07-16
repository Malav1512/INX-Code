public class TextUtils {
    public static String toHtml(String text) {
        if (String.isBlank(text)) return '';
        return text
            .replace('\r\n', '<br/>')
            .replace('\n', '<br/>')
            .replace('\r', '<br/>');
    }
}