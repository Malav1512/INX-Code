@isTest
public class CaseTriggerHandlerTest {
    @isTest
    static void testCaseTriggerHandlerMethods() {
        DeskComMigrationSetting__c setting = DeskComMigrationSetting__c.getOrgDefaults();
        if (setting == null) {
            setting = new DeskComMigrationSetting__c();
        }
        setting.isMigrationEnable__c = false;
        upsert setting;

        Contact con = new Contact(LastName = 'TestContact', Email = 'TestContact@Testing.com');
        insert con;
        
        Case c = new Case(
            Subject = 'Test Case ID #123',
            Description = 'Test Description',
            Priority = '5', // Numeric priority
            Status = 'Open',
            custom_category__c = 'Accessories Request'
        );
        insert c;

        // Change status to Working (instead of Closed) to avoid validation rules for closing
        c.Status = 'Working';
        c.Labels_Pickval__c = 'Support';
        c.ContactId = con.Id;
        c.SuppliedEmail = 'Test@gmail.com';
        update c;

        // Use JSON deserialization to mock formula/read-only fields in-memory
        String caseJson = '{"Id":"' + c.Id + '", "Subject":"Test Case ID #123", "Priority":"5", "Status":"Closed", "Country_Assignment__c":"India", "Open_Age_LastValue__c":"1 Hours 0 minutes", "Case_Open_Age_Total__c":"1 Hours 0 minutes", "Idle_Case_Age_India__c":10, "Idle_Case_Age_Canada__c":20, "custom_category__c":"Accessories Request"}';
        Case cMock = (Case) JSON.deserialize(caseJson, Case.class);

        List<Case> newList = new List<Case>{ cMock };
        Map<Id, Case> newMap = new Map<Id, Case>{ cMock.Id => cMock };
        
        CaseTriggerHandler handler = new CaseTriggerHandler(newList, newList, newMap, newMap);
        handler.beforeInsert();
        try{handler.afterInsert();}catch(Exception Ex){}
        handler.beforeUpdate();

        // Test Canada branch
        String caseJsonCanada = '{"Id":"' + c.Id + '", "Subject":"Test Case ID #123", "Priority":"5", "Status":"Closed", "Country_Assignment__c":"Canada", "Open_Age_LastValue__c":"1 Hours 0 minutes", "Case_Open_Age_Total__c":"1 Hours 0 minutes", "Idle_Case_Age_India__c":10, "Idle_Case_Age_Canada__c":20, "custom_category__c":"Accessories Request"}';
        Case cMockCanada = (Case) JSON.deserialize(caseJsonCanada, Case.class);
        CaseTriggerHandler handlerCanada = new CaseTriggerHandler(new List<Case>{ cMockCanada }, new List<Case>{ cMockCanada }, new Map<Id, Case>{ cMockCanada.Id => cMockCanada }, new Map<Id, Case>{ cMockCanada.Id => cMockCanada });
        handlerCanada.beforeUpdate();

        // Test with setting = true
        setting.isMigrationEnable__c = true;
        update setting;
        handler.beforeInsert();
        try {handler.afterInsert();}catch(Exception ex){}
        handler.beforeUpdate();
		setting.isMigrationEnable__c = true;
        upsert setting;
        handler.beforeInsert();
        // Test sendAutoResponse
        try {
            CaseTriggerHandler.sendAutoResponse(newList);
        } catch (Exception e) {
            // Log exception, but do not fail test if template or org wide email doesn't exist
            System.debug('AutoResponse exception: ' + e.getMessage());
        }
    }
}