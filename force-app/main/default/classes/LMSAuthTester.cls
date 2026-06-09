public with sharing class LMSAuthTester {

    public static void test() {

        String token =
            LMSAuthService.getAccessToken();

        System.debug(
            'Token Length = ' +
            token.length()
        );

        System.debug(
            'Token Preview = ' +
            token.left(50)
        );
    }
}