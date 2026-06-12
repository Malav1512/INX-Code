@isTest
public class LMSDataImporterTest {

    @isTest
    static void testImportSuccess() {
        String jsonPayload = '{\n' +
            '  "success": true,\n' +
            '  "statusCode": 0,\n' +
            '  "data": [\n' +
            '    {\n' +
            '      "LMS_EndUserId": 10203,\n' +
            '      "SF_EndUserId": "",\n' +
            '      "name": "Acme End User",\n' +
            '      "aliasName": "Acme EU",\n' +
            '      "customization": true,\n' +
            '      "city": "Austin",\n' +
            '      "country": "USA",\n' +
            '      "territory": "Texas",\n' +
            '      "userCount": 5,\n' +
            '      "isActive": true,\n' +
            '      "contacts": [\n' +
            '        {\n' +
            '          "LMS_ContactId": 9876,\n' +
            '          "firstName": "John",\n' +
            '          "lastName": "Doe",\n' +
            '          "email": "johndoe@example.com",\n' +
            '          "position": "Manager"\n' +
            '        }\n' +
            '      ],\n' +
            '      "servers": [\n' +
            '        {\n' +
            '          "LMS_ServerId": 5544,\n' +
            '          "name": "Prod Server A",\n' +
            '          "serverEnvironment": 1,\n' +
            '          "operatingSystem": 1,\n' +
            '          "machineKey": "MCH-KEY-999",\n' +
            '          "isActive": true,\n' +
            '          "licenses": [\n' +
            '            {\n' +
            '              "licenseKey": "LIC-KEY-IMPORT-001",\n' +
            '              "dateExpires_UTC": "2027-12-31T00:00:00.000Z",\n' +
            '              "additionalFeatures": [\n' +
            '                { "featureName": "Advanced Reporting" }\n' +
            '              ]\n' +
            '            }\n' +
            '            ]\n' +
            '        }\n' +
            '      ]\n' +
            '    }\n' +
            '  ]\n' +
            '}';

        Test.startTest();
        List<Id> importedIds = LMSDataImporter.importLMSData(jsonPayload);
        Test.stopTest();

        System.assertEquals(1, importedIds.size(), 'Should have successfully imported one Account.');
        
        Account acc = [SELECT Name, LMS_End_User_Id__c FROM Account WHERE Id = :importedIds[0]];
        System.assertEquals('Acme End User', acc.Name);
        System.assertEquals('10203', acc.LMS_End_User_Id__c);

        Contact con = [SELECT FirstName, LastName, Email, Title FROM Contact WHERE AccountId = :acc.Id LIMIT 1];
        System.assertEquals('John', con.FirstName);
        System.assertEquals('johndoe@example.com', con.Email);

        Server__c srv = [SELECT Name, ServerId__c, MachineKey__c FROM Server__c WHERE Account__c = :acc.Id LIMIT 1];
        System.assertEquals('Prod Server A', srv.Name);
        System.assertEquals(5544, srv.ServerId__c);

        License__c lic = [SELECT Name, Server__c FROM License__c WHERE Server__c = :srv.Id LIMIT 1];
        System.assertEquals('LIC-KEY-IMPORT-001', lic.Name);

        License_Feature__c feat = [SELECT FeatureName__c FROM License_Feature__c WHERE License__c = :lic.Id LIMIT 1];
        System.assertEquals('Advanced Reporting', feat.FeatureName__c);
    }

    @isTest
    static void testImportValidation() {
        Boolean exceptionThrown = false;
        try {
            LMSDataImporter.importLMSData('');
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        System.assert(exceptionThrown, 'Should throw AuraHandledException on blank JSON.');
    }
}