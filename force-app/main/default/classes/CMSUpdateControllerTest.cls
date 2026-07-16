@isTest
public class CMSUpdateControllerTest {
    @isTest
    static void testUpdateController() {
        Knowledge_Update__c upd = new Knowledge_Update__c(
            Title__c = 'Test Update Controller', 
            Sequence__c = 1,
            Active__c = true
        );

        Knowledge_Update__c savedUpd = CMSUpdateController.saveUpdate(upd);
        try{
            upd.Update_Type__c = '12345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890';
            Knowledge_Update__c savedUpd1 = CMSUpdateController.saveUpdate(upd);
        }catch(Exception ex){}
        System.assertNotEquals(null, savedUpd.Id, 'Should save update successfully');

        CMSUpdateController.reorderUpdates(new List<Id>{ savedUpd.Id });
        try{CMSUpdateController.reorderUpdates(new List<Id>{ Userinfo.getUserId() });}catch(Exception ex){}
        CMSUpdateController.deleteUpdate(savedUpd.Id);
        System.assertEquals(0, [SELECT count() FROM Knowledge_Update__c WHERE Id = :savedUpd.Id], 'Update should be deleted');
    }
}