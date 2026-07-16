@isTest
private class PSTAPIServiceTest {

    // Mock class for simple single-response scenarios
    private class PSTAPIMock implements HttpCalloutMock {
        private Integer statusCode;
        private String responseBody;

        public PSTAPIMock(Integer statusCode, String responseBody) {
            this.statusCode = statusCode;
            this.responseBody = responseBody;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(responseBody);
            res.setHeader('Content-Type', 'application/json');
            return res;
        }
    }

    // Better mock that distinguishes token endpoint vs place endpoint
    private class PSTMultiMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            String endpoint = req.getEndpoint();

            if (endpoint.contains('Token_Endpoint') || endpoint.contains('token')) {
                // Mock token response
                res.setStatusCode(200);
                res.setBody('{"access_token":"mock_token_12345ABC","token_type":"Bearer"}');
            } 
            else if (endpoint.contains('/connect/rev/sales-transaction/actions/place')) {
                // Mock successful place response
                res.setStatusCode(201);
                res.setBody('{' +
                    '"isSuccess": true,' +
                    '"salesTransactionId": "a1Sxx0000001234",' +
                    '"requestIdentifier": "req-12345",' +
                    '"statusURL": "/services/data/v65.0/connect/rev/sales-transaction/a1Sxx0000001234"' +
                    '}');
            } 
            else {
                res.setStatusCode(404);
                res.setBody('{"error":"Endpoint not mocked"}');
            }
            return res;
        }
    }

    @TestSetup
    static void setupTestData() {
        // Create realistic test data using the provided factory
        RevenueTestDataFactory.setupRevenueTestData();
    }

    @isTest
    static void testBuildPayloadForQuote_BasicStructure() {
        // -------------------------------------------------
        // GIVEN
        // -------------------------------------------------
        Opportunity opp = [
            SELECT Id, AccountId
            FROM Opportunity
            WHERE Name = 'Honey Opp'
            LIMIT 1
        ];

        Quote existingQuote = [
            SELECT Id, Name, OpportunityId, QuoteAccountId 
            FROM Quote 
            WHERE OpportunityId = :opp.Id 
            LIMIT 1
        ];

        // Sample line items (as would come from your flow/process)
        List<Map<String, Object>> lineItems = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Product2Id'  => [SELECT Id FROM Product2 WHERE ProductCode = 'TP001' LIMIT 1].Id,
                'Quantity'    => 3,
                'UnitPrice'   => 1200,
                'Description' => 'Test Enterprise License - 3 users'
            },
            new Map<String, Object>{
                'Product2Id'  => [SELECT Id FROM Product2 WHERE ProductCode = 'DA001' LIMIT 1].Id,
                'Quantity'    => 5,
                'UnitPrice'   => 250,
                'Description' => 'Device Annual Support'
            }
        };

        // Sample relationship descriptors (QLR)
        List<Map<String, Object>> relDescriptors = new List<Map<String, Object>>{
            new Map<String, Object>{
                'SourceLineItemReference' => 'refQuoteLineItem1',
                'TargetLineItemReference' => 'refQuoteLineItem2',
                'RelationshipType'        => 'Bundled',
                'SourceQuantityFactor'    => 1,
                'TargetQuantityFactor'    => 1
            }
        };

        // Additional quote fields to merge
        Map<String, Object> extraQuoteFields = new Map<String, Object>{
            'Status'            => 'Draft',
            'ExpirationDate'    => Date.today().addDays(30),
            'BillingCountry'    => 'India',
            'End_Customer__c'   => opp.AccountId,
            'CloneQuote__c'     => true
            //'Clone_Quote_Refresh__c' => true
        };

        Test.startTest();

        // -------------------------------------------------
        // WHEN
        // -------------------------------------------------
        Map<String, Object> payload = PSTAPIService.buildPayloadForQuote(
            'New Cloned Quote ' + Datetime.now().format('yyyyMMdd_HHmmss'),
            opp.Id,
            existingQuote.QuoteAccountId,
            null, // pricebookId is optional
            lineItems,
            relDescriptors,
            extraQuoteFields
        );

        Test.stopTest();

        // -------------------------------------------------
        // THEN
        // -------------------------------------------------
        System.assertNotEquals(null, payload, 'Payload map should be generated');

        System.assertEquals('Force', payload.get('pricingPref'));
        System.assertEquals('skip', payload.get('catalogRatesPref'));

        Map<String, Object> graph = (Map<String, Object>) payload.get('graph');
        System.assertNotEquals(null, graph);
        System.assertEquals('createQuote', graph.get('graphId'));

        List<Object> records = (List<Object>) graph.get('records');
        Integer expectedRecordCount = 1 + lineItems.size() + relDescriptors.size();
        System.assertEquals(expectedRecordCount, records.size(),
            'Should contain 1 quote + ' + lineItems.size() + ' line items + ' + relDescriptors.size() + ' relationships');

        // Basic check on quote record
        Map<String, Object> firstRecord = (Map<String, Object>) records[0];
        Map<String, Object> quoteRecord = (Map<String, Object>) firstRecord.get('record');
        System.assertEquals('Quote', ((Map<String, Object>)quoteRecord.get('attributes')).get('type'));
        System.assertEquals(true, quoteRecord.get('CloneQuote__c'));
        //System.assertEquals(true, quoteRecord.get('Clone_Quote_Refresh__c'));
        System.assertEquals('Draft', quoteRecord.get('Status'));
    }

    @isTest
    static void testPlaceQuote_Success() {
        // Set multi-purpose mock
        Test.setMock(HttpCalloutMock.class, new PSTMultiMock());

        // Minimal payload for testing the call (real code would use buildPayloadForQuote)
        Map<String, Object> samplePayload = new Map<String, Object>{
            'pricingPref' => 'Force',
            'graph' => new Map<String, Object>{
                'graphId' => 'createQuote',
                'records' => new List<Object>()
            }
        };

        Test.startTest();
        PSTAPIService.QuotePlacementResponse response = PSTAPIService.placeQuote(samplePayload);
        Test.stopTest();

        // Assertions
        System.assertEquals(true, response.isSuccess, 'Placement should be successful');
        System.assertEquals('a1Sxx0000001234', response.salesTransactionId, 'salesTransactionId mismatch');
        System.assertNotEquals(null, response.requestIdentifier);
        System.assertNotEquals(null, response.statusURL);
    }

    @isTest
    static void testPlaceQuote_ErrorHandling() {
        // Mock error response
        Test.setMock(HttpCalloutMock.class, new PSTAPIMock(400, 
            '{"errorCode":"BAD_REQUEST","message":"Invalid reference in graph"}'));

        Map<String, Object> dummyPayload = new Map<String, Object>{ 'dummy' => 'value' };

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            PSTAPIService.placeQuote(dummyPayload);
        } catch (PSTAPIService.PSTException e) {
            exceptionThrown = true;
            System.assert(e.getMessage().contains('PST API error 400'));
            System.assert(e.getMessage().contains('Invalid reference'));
        }
        Test.stopTest();

        System.assert(exceptionThrown, 'PSTException should be thrown on 400 response');
    }
}