/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 01-06-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class PSTAPIService {

    private static final String API_VERSION = 'v65.0';
    // private static final String ENDPOINT =
    //     '/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';

    // Use Named Credential here
    private static final String ENDPOINT =
        'callout:RLM_API_Call/services/data/' + API_VERSION + '/connect/rev/sales-transaction/actions/place';

    // Access token cache
    // private static String cachedToken;

    // private static PSTAPI_Config__mdt getConfig() {
    //     return PSTAPI_Config__mdt.getInstance('Default');
    // }

    // public static String getAccessToken(String clientId, String clientSecret) {
    //     String tokenEndpoint = getConfig().Token_Endpoint__c;
        
    //     Http http = new Http();
    //     HttpRequest request = new HttpRequest();
    //     request.setEndpoint(tokenEndpoint);
    //     request.setMethod('POST');
    //     request.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        
    //     String body = 'grant_type=client_credentials' +
    //                   '&client_id=' + EncodingUtil.urlEncode(clientId, 'UTF-8') +
    //                   '&client_secret=' + EncodingUtil.urlEncode(clientSecret, 'UTF-8');
        
    //     request.setBody(body);
        
    //     HttpResponse response = http.send(request);
        
    //     if (response.getStatusCode() == 200) {
    //         Map<String, Object> jsonResponse = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
    //         return (String) jsonResponse.get('access_token');
    //     } else {
    //         System.debug('Error fetching access token: ' + response.getStatusCode() + ' ' + response.getBody());
    //         return null;
    //     }
    // }

    // private static String getToken() {
    //     if (cachedToken != null) return cachedToken;

    //     // Replace with your actual auth broker method
    //     cachedToken = getAccessToken(
    //         getConfig().Client_Id__c,
    //         getConfig().Client_Secret__c
    //     );
    //     System.debug('Token' + cachedToken);
    //     return cachedToken;
    // }



    // private static String getBaseUrl() {
    //     return URL.getOrgDomainUrl().toExternalForm();
    // }

    // MAIN METHOD
    // public static QuotePlacementResponse placeQuote(Map<String,Object> pstPayload) {

    //     HttpRequest req = new HttpRequest();
    //     req.setEndpoint( getBaseUrl() + ENDPOINT );
    //     req.setMethod('POST');
    //     req.setHeader('Content-Type', 'application/json');
    //     req.setHeader('Authorization', 'Bearer ' + getToken());

    //     String body = JSON.serialize(pstPayload);
    //     System.debug('📤 PST FINAL JSON BODY: ' + body);
    //     System.debug('📦 Payload size: ' + body.length());
        

    //     req.setBody(body);

    //     Http http = new Http();
    //     req.setTimeout(120000);
    //     HttpResponse res = http.send(req);

    //     System.debug('📥 PST Response Status: ' + res.getStatusCode());
    //     System.debug('📥 PST Response Body: ' + res.getBody());

    //     if (res.getStatusCode() != 200 && res.getStatusCode() != 201) {
    //         throw new PSTException('PST API error ' + res.getStatusCode() + ': ' + res.getBody());
    //     }

    //     return (QuotePlacementResponse)JSON.deserialize(
    //         res.getBody(),
    //         QuotePlacementResponse.class
    //     );
    // }

     public static QuotePlacementResponse placeQuote(Map<String,Object> pstPayload) {

        HttpRequest req = new HttpRequest();

        req.setEndpoint(ENDPOINT);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');

        String body = JSON.serialize(pstPayload);
        System.debug(' PST FINAL JSON BODY: ' + body);
        System.debug(' Payload size: ' + body.length());

        req.setBody(body);

        Http http = new Http();
        req.setTimeout(120000);

        HttpResponse res = http.send(req);

        System.debug('📥 PST Response Status: ' + res.getStatusCode());
        System.debug('📥 PST Response Body: ' + res.getBody());

        if (res.getStatusCode() != 200 && res.getStatusCode() != 201) {
            throw new PSTException('PST API error ' + res.getStatusCode() + ': ' + res.getBody());
        }

        return (QuotePlacementResponse)JSON.deserialize(
            res.getBody(),
            QuotePlacementResponse.class
        );
    }

    /** 
     * Build FULL PST Payload Map based on: 
     *  - Quote fields
     *  - Line Items
     *  - Relationship Descriptors
     */ 
    public static Map<String, Object> buildPayloadForQuote( 
        String quoteName, 
        String opportunityId, 
        String quoteAccountId, 
        String pricebookId, // optional (we may skip if your flow sets PB) 
        List<Map<String, Object>> lineItems, 
        List<Map<String, Object>> relationshipDescriptors,
        Map<String, Object> quoteFields  // NEW: All additional Quote fields
    ) { 

        Map<String, Object> payload = new Map<String, Object>(); 

        // ==== STATIC CONFIG ==== 
        payload.put('pricingPref', 'Force'); 
        payload.put('catalogRatesPref', 'skip'); 

        Map<String, Object> configPref = new Map<String, Object>{ 
            'configurationMethod' => 'Force', 
            'configurationOptions' => new Map<String, Object>{ 
                'validateProductCatalog'      => true,
                'validateAmendRenewCancel'    => true,
                'executeConfigurationRules'   => true,
                'addDefaultConfiguration'     => true
            } 
        }; 
        payload.put('configurationPref', configPref); 

        // ==== GRAPH BLOCK ==== 
        Map<String, Object> graph = new Map<String, Object>(); 
        graph.put('graphId', 'createQuote'); 

        List<Object> records = new List<Object>(); 

        // ------------------------------------------ 
        // QUOTE NODE 
        // ------------------------------------------ 
        Map<String, Object> quoteRec = new Map<String, Object>{ 
            'referenceId' => 'refQuote', 
            'record' => new Map<String, Object>{ 
                'attributes' => new Map<String, Object>{ 
                    'type'   => 'Quote',
                    'method' => 'POST' 
                }, 
                'Name' => quoteName, 
                'OpportunityId' => opportunityId, 
                'QuoteAccountId' => quoteAccountId, 
                'CloneQuote__c' => true
                //'Clone_In_Progress__c' => true
                //'Clone_Quote_Refresh__c'=> true
            } 
        }; 

        // NEW: Merge ALL quoteFields into Quote record
        if (quoteFields != null) {
            Map<String, Object> quoteRecordMap = (Map<String, Object>) quoteRec.get('record');
            for (String field : quoteFields.keySet()) {
                quoteRecordMap.put(field, quoteFields.get(field));
            }
        }

        records.add(quoteRec); 

        // ------------------------------------------ 
        // QUOTE LINE ITEMS 
        // ------------------------------------------ 
        Integer idx = 1; 
        for (Map<String, Object> li : lineItems) { 

            Map<String, Object> liRecord = new Map<String, Object>(); 
            liRecord.put('referenceId', 'refQuoteLineItem' + idx);

            // ❌ inner → reserved  
            // ✔ qliNode → safe
            Map<String, Object> qliNode = new Map<String, Object>(); 
            qliNode.put('attributes', new Map<String, Object>{ 
                'type'   => 'QuoteLineItem',
                'method' => 'POST' 
            }); 

            qliNode.put('QuoteId', '@{refQuote.id}'); 

            for (String key : li.keySet()) { 
                qliNode.put(key, li.get(key)); 
            } 

            liRecord.put('record', qliNode); 
            records.add(liRecord); 
            idx++; 
        } 

        // ------------------------------------------ 
        // RELATIONSHIPS (QLR) 
        // ------------------------------------------ 
        Integer relIdx = 1; 
        for (Map<String, Object> r : relationshipDescriptors) { 

            Map<String, Object> relMap = new Map<String, Object>(); 
            relMap.put('referenceId', 'refQLR' + relIdx);

            // recInner → reserved  
            // qlrNode → safe
            Map<String, Object> qlrNode = new Map<String, Object>(); 
            qlrNode.put('attributes', new Map<String, Object>{ 
                'type'   => 'QuoteLineRelationship',
                'method' => 'POST' 
            }); 

            for (String k : r.keySet()) { 
                qlrNode.put(k, r.get(k)); 
            } 

            relMap.put('record', qlrNode); 
            records.add(relMap); 
            relIdx++; 
        } 

        graph.put('records', records); 
        payload.put('graph', graph); 

        return payload; 
    }

    // --------------------------------------
    // RESPONSE WRAPPER
    // --------------------------------------
    public class QuotePlacementResponse {
        public Boolean isSuccess;
        public String salesTransactionId;
        public List<Object> responseError;
        public String requestIdentifier;
        public String statusURL;
    }

    public class PSTException extends Exception {}
}