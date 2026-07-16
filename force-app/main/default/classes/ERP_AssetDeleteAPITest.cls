@IsTest
private class ERP_AssetDeleteAPITest {

    // =========================================================
    // Test Data
    // =========================================================
    private static List<Asset_Line_Item__c> createALIData() {

        // -------------------------------------------------
        // Account
        // -------------------------------------------------
        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;

        // -------------------------------------------------
        // Asset
        // -------------------------------------------------
        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = acc.Id,
            Quantity = 3
        );
        insert ast;

        // -------------------------------------------------
        // Asset Line Items
        // -------------------------------------------------
        List<Asset_Line_Item__c> aliList = new List<Asset_Line_Item__c>();

        for (Integer i = 1; i <= 3; i++) {

            Asset_Line_Item__c ali = new Asset_Line_Item__c(
                SerialNumber__c = 'SN00' + i,
                Asset__c = ast.Id
            );

            aliList.add(ali);
        }

        insert aliList;

        return aliList;
    }

    // =========================================================
    // Test : Successful Delete
    // =========================================================
    @IsTest
    static void testDeleteSuccess() {

        createALIData();

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        req.addParameter('ids', 'SN001');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.ERPResponse response =
            ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, response.success);
        System.assertEquals(1, response.results.size());

        System.assertEquals(
            'DELETED',
            response.results[0].status
        );

        System.assertEquals(
            'SN001',
            response.results[0].orderId
        );
    }

    // =========================================================
    // Test : Record Not Found
    // =========================================================
    @IsTest
    static void testDeleteNotFound() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        req.addParameter('ids', 'INVALID-SN');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.ERPResponse response =
            ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, response.success);

        System.assertEquals(
            'NOT_FOUND',
            response.results[0].status
        );
    }

    // =========================================================
    // Test : Missing Query Param
    // =========================================================
    @IsTest
    static void testDeleteMissingIds() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.ERPResponse response =
            ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);

        System.assertEquals(
            'FAILED',
            response.results[0].status
        );

        System.assertEquals(400, RestContext.response.statusCode);
    }

    // =========================================================
    // Test : Blank IDs
    // =========================================================
    @IsTest
    static void testDeleteBlankIds() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        req.addParameter('ids', ' , , ');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.ERPResponse response =
            ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        System.assertEquals(false, response.success);

        System.assertEquals(
            'FAILED',
            response.results[0].status
        );

        System.assertEquals(400, RestContext.response.statusCode);
    }

    // =========================================================
    // Test : Multiple Mixed Results
    // =========================================================
    @IsTest
    static void testDeleteMultipleMixedResults() {

        createALIData();

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        req.addParameter(
            'ids',
            'SN001,SN002,INVALID'
        );

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.ERPResponse response =
            ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        System.assertEquals(true, response.success);
        System.assertEquals(3, response.results.size());

        Boolean deletedFound = false;
        Boolean notFoundFound = false;

        for (ERP_AssetDeleteAPI.ResultWrapper r :
             response.results) {

            if (r.status == 'DELETED') {
                deletedFound = true;
            }

            if (r.status == 'NOT_FOUND') {
                notFoundFound = true;
            }
        }

        System.assertEquals(true, deletedFound);
        System.assertEquals(true, notFoundFound);
    }

    // =========================================================
    // Test : Asset Quantity Update
    // =========================================================
    @IsTest
    static void testAssetQuantityUpdate() {

        List<Asset_Line_Item__c> aliList = createALIData();

        Asset ast = [
            SELECT Id, Quantity
            FROM Asset
            LIMIT 1
        ];

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/erp/asset/delete';
        req.httpMethod = 'DELETE';

        req.addParameter('ids', 'SN001');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        ERP_AssetDeleteAPI.doDelete();

        Test.stopTest();

        Asset updatedAsset = [
            SELECT Id, Quantity
            FROM Asset
            WHERE Id = :ast.Id
        ];

        System.assertEquals(2, updatedAsset.Quantity);
    }
}