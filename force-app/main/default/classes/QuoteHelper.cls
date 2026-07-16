/**
* @File Name : QuoteHelper.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : December 15, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | December 15, 2025 |   | Initial Version
**/

public class QuoteHelper {
	@AuraEnabled
	public static void LightningStudio(){
		System.debug('Lightning Studio');
	}
	@AuraEnabled(cacheable=true)
    public static Id getSyncQuote(Id oppId) {
        if (oppId == null) {
            return null;
        }
        // NOTE: change IsSyncing__c to the correct API name if your org uses a different field
        List<Quote> qList = [
            SELECT Id
            FROM Quote
            WHERE OpportunityId = :oppId
            AND IsSyncing = true
            LIMIT 1
        ];
        return qList.isEmpty() ? null : qList[0].Id;
    }
}