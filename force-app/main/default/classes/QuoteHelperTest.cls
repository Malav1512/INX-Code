/**
* @File Name : QuoteHelperTest.cls
* @Description : Test class for QuoteHelper
* @Author :
* @Last Modified By :
* @Last Modified On : December 15, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | December 15, 2025 |   | Initial Version
**/

@isTest(testFor='ApexClass:QuoteHelper')
public class QuoteHelperTest {

    // -------------------------------------------------
    // TEST SETUP
    // -------------------------------------------------
    @TestSetup
    static void setupTestData() {
        // Use the factory to create all test data
        RevenueTestDataFactory.setupRevenueTestData();
    }
@isTest
    static void testGetSyncQuote_WhenQuoteIsSyncing() {
        Opportunity opp = [ SELECT Id FROM Opportunity WHERE Name = 'Honey Opp' LIMIT 1
        ];
        
        Quote qt = [SELECT Id,IsSyncing  FROM Quote WHERE OpportunityId = :opp.Id LIMIT 1];
        opp.SyncedQuoteId = qt.Id;
		update opp;
        
        Test.startTest();
        Id syncQuoteId = QuoteHelper.getSyncQuote(opp.Id);
        Id syncQuoteId1 = QuoteHelper.getSyncQuote(null);
        Test.stopTest();
        
        System.assertNotEquals(null, syncQuoteId, 'Should return the syncing quote ID');
        System.assertEquals(qt.Id, syncQuoteId, 'Should return the correct quote ID');
    }
        
}