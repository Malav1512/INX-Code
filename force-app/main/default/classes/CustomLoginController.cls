public WITHOUT sharing class CustomLoginController {
    @AuraEnabled
    public static String login(String username, String password, String startUrl) {
        try {
            // Site.login returns the URL to redirect to if login is successful
            ApexPages.PageReference pageRef = System.Site.login(username, password, startUrl);
            if (pageRef != null) {
                return pageRef.getUrl();
            }
            return null;
        } 
        catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static Boolean forgotPassword(String username) {
        try {
            if (String.isBlank(username)) {
                throw new AuraHandledException('Username/Email is required.');
            }
            return System.Site.forgotPassword(username);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}
