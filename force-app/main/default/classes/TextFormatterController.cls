public class TextFormatterController {
    
    public String rawText { get; set; }
    
    public String formattedText {
        get {
            // ✅ Using shared TextUtils
            return TextUtils.toHtml(rawText);
        }
    }
}