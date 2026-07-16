/**
 * @class       LMS_NamedCredentialTester
 * @description Simple utility class to verify your Named Credential
 *              (callout:LMS_API) is configured correctly.
 *
 *              HOW TO RUN:
 *              1. Open Developer Console → Debug → Open Execute Anonymous Window
 *              2. Paste this line and click Execute:
 *                    LMS_NamedCredentialTester.testConnection();
 *              3. Check the Debug Log for results.
 */
public class LMS_NamedCredentialTester {

    /**
     * @description Step 1 — Tests if Named Credential URL is reachable at all.
     *              Does a simple GET to the base URL. Even a 404 means it connected!
     *
     *              Run this first to confirm the Named Credential + Remote Site is working.
     */
    public static void testConnection() {
        System.debug('');
        System.debug('======================================================');
        System.debug('   LMS Named Credential — Connection Test');
        System.debug('======================================================');

        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:LMS_API'); // just the base URL
            req.setMethod('GET');
            req.setTimeout(10000); // 10 seconds

            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug('✅ CONNECTED! Named Credential is working.');
            System.debug('   HTTP Status Code : ' + res.getStatusCode());
            System.debug('   HTTP Status Text : ' + res.getStatus());
            System.debug('   Response Body    : ' + res.getBody().abbreviate(500));

            if (res.getStatusCode() == 200) {
                System.debug('🎉 Perfect — Got HTTP 200. Endpoint is live.');
            } else if (res.getStatusCode() == 401) {
                System.debug('⚠️  Got HTTP 401 — Named Credential connected but auth is needed.');
                System.debug('   This is EXPECTED at this stage. Proceed to testAuth().');
            } else if (res.getStatusCode() == 404) {
                System.debug('⚠️  Got HTTP 404 — Named Credential connected but path not found.');
                System.debug('   This is FINE — base URL works. The path just does not exist.');
            } else {
                System.debug('ℹ️  Got HTTP ' + res.getStatusCode() + ' — Check what this means for your LMS API.');
            }

        } catch (System.CalloutException e) {
            System.debug('❌ FAILED — Named Credential NOT working.');
            System.debug('   Error: ' + e.getMessage());
            System.debug('');
            System.debug('   TROUBLESHOOT:');
            System.debug('   1. Setup → Named Credentials → confirm Name = "LMS_API"');
            System.debug('   2. Setup → Named Credentials → confirm URL has no typo');
            System.debug('   3. Permission Set → External Credential Principal Access → confirm Principal is Enabled');
        }

        System.debug('======================================================');
    }

    /**
     * @description Step 2 — Tests the LMS Auth endpoint specifically.
     *              Calls /auth/token with Client ID + Secret from Custom Metadata.
     *
     *              Run this after testConnection() passes.
     *
     *              Replace CLIENT_ID and CLIENT_SECRET with your actual values
     *              if Custom Metadata is not set up yet.
     */
    public static void testAuth() {
        System.debug('');
        System.debug('======================================================');
        System.debug('   LMS Auth Endpoint — Token Test');
        System.debug('======================================================');

        // ── Replace these if you haven't set up Custom Metadata yet ──
        String clientId     = 'YOUR_CLIENT_ID';
        String clientSecret = 'YOUR_CLIENT_SECRET';
        // ─────────────────────────────────────────────────────────────

        try {
            // Build auth request body
            Map<String, String> bodyMap = new Map<String, String>{
                'grant_type'    => 'client_credentials',
                'client_id'     => clientId,
                'client_secret' => clientSecret
            };

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:LMS_API/api/v1/auth/token'); // ← adjust path if different
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');
            req.setBody(JSON.serialize(bodyMap));
            req.setTimeout(15000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug('   HTTP Status Code : ' + res.getStatusCode());
            System.debug('   Response Body    : ' + res.getBody().abbreviate(500));

            if (res.getStatusCode() == 200) {
                System.debug('✅ AUTH SUCCESS — Got access token from LMS!');

                // Try to parse the token out
                Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                String token = (String) parsed.get('access_token');

                if (String.isNotBlank(token)) {
                    // Show only first 20 chars for security
                    System.debug('   Access Token (preview): ' + token.left(20) + '...');
                    System.debug('🎉 Everything is working! Named Credential + Auth = PASS.');
                } else {
                    System.debug('⚠️  HTTP 200 but no access_token in response. Check response body above.');
                }

            } else if (res.getStatusCode() == 401) {
                System.debug('❌ AUTH FAILED — Invalid Client ID or Client Secret.');
                System.debug('   Check your credentials and try again.');
            } else if (res.getStatusCode() == 404) {
                System.debug('❌ AUTH ENDPOINT NOT FOUND — Check the auth URL path.');
                System.debug('   Current path: /api/v1/auth/token');
                System.debug('   Update testAuth() with the correct path from your LMS docs.');
            } else {
                System.debug('❌ Unexpected response. See status + body above.');
            }

        } catch (System.CalloutException e) {
            System.debug('❌ CALLOUT FAILED — ' + e.getMessage());
            System.debug('   Run testConnection() first to diagnose.');
        }

        System.debug('======================================================');
    }
}