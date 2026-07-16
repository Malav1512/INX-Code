global class QLISortOrderPostHook implements RevSignaling.SignalingApexProcessor {

    public virtual class BaseException extends Exception {}
    public class OtherException extends BaseException {}

    public RevSignaling.TransactionResponse execute(RevSignaling.TransactionRequest request) {
        System.debug('=== ENTERING QLISortOrderPostHook.execute ===');

        String contextId = request.ctxInstanceId;
        System.debug('QLISortOrderPostHook: contextId = ' + contextId);

        Context.IndustriesContext industriesContext = new Context.IndustriesContext();
        
        // STEP 1 - Query SalesTransactionItem nodes from the context
        System.debug('--- STEP 1: Querying SalesTransactionItem nodes ---');
        Map<String, Object> inputQueryItem = new Map<String, Object>{
            'contextId' => contextId,
            'tags' => new List<String>{ 'SalesTransactionItem' }
        };
        System.debug('QLISortOrderPostHook: queryTags input = ' + JSON.serialize(inputQueryItem));

        Map<String, Object> itemQueryOutput = industriesContext.queryTags(inputQueryItem);
        System.debug('QLISortOrderPostHook: queryTags raw output = ' + JSON.serialize(itemQueryOutput));

        Map<String, Object> itemQueryResult = (Map<String, Object>) itemQueryOutput.get('queryResult');
        List<Object> itemData = (List<Object>) itemQueryResult.get('SalesTransactionItem');

        System.debug('QLISortOrderPostHook: Total SalesTransactionItem nodes found = ' + (itemData != null ? itemData.size() : 0));

        if (itemData == null || itemData.isEmpty()) {
            System.debug('QLISortOrderPostHook: No items found — returning SUCCESS with no updates');
            RevSignaling.TransactionResponse response = new RevSignaling.TransactionResponse();
            response.status = RevSignaling.TransactionStatus.SUCCESS;
            return response;
        }

        // STEP 2 - Build the update list for Sort Order
        System.debug('--- STEP 2: Building SortOrder assignments ---');
        List<Map<String, Object>> itemNodeUpdates = new List<Map<String, Object>>();
        Integer currentSortValue = 10;
        Integer itemIndex = 0;

        for (Object itemObj : itemData) {
            itemIndex++;
            Map<String, Object> itemNode = (Map<String, Object>) itemObj;
            
            // Log the full item node for inspection
            System.debug('  [ITEM #' + itemIndex + '] Full node data = ' + JSON.serialize(itemNode));

            List<Object> dataPath = (List<Object>) itemNode.get('dataPath');
            System.debug('  [ITEM #' + itemIndex + '] Original dataPath = ' + JSON.serialize(dataPath));
            
            // Remove the contextId from the path to target the specific node
            dataPath.remove(0); 
            System.debug('  [ITEM #' + itemIndex + '] Trimmed dataPath (after removing contextId) = ' + JSON.serialize(dataPath));

            itemNodeUpdates.add(new Map<String, Object>{
                'nodePath' => new Map<String, Object>{ 'dataPath' => dataPath },
                'attributes' => new List<Object>{
                    new Map<String, Object>{
                        'attributeName' => 'ItemSortOrder',
                        'attributeValue' => currentSortValue
                    }
                }
            });

            System.debug('  [ITEM #' + itemIndex + '] ASSIGN SortOrder = ' + currentSortValue);
            currentSortValue += 10;
        }

        System.debug('QLISortOrderPostHook: Total items to update = ' + itemNodeUpdates.size());

        // STEP 3 - Submit the context update
        System.debug('--- STEP 3: Submitting context update ---');
        if (!itemNodeUpdates.isEmpty()) {
            Map<String, Object> updateInput = new Map<String, Object>{
                'contextId' => contextId,
                'nodePathAndAttributes' => itemNodeUpdates
            };
            System.debug('QLISortOrderPostHook: updateContextAttributes input = ' + JSON.serialize(updateInput));
            industriesContext.updateContextAttributes(updateInput);
            System.debug('QLISortOrderPostHook: updateContextAttributes completed successfully');
        }

        // STEP 4 - Return success status
        System.debug('--- STEP 4: Returning SUCCESS ---');
        RevSignaling.TransactionResponse response = new RevSignaling.TransactionResponse();
        response.status = RevSignaling.TransactionStatus.SUCCESS;
        System.debug('=== EXITING QLISortOrderPostHook.execute ===');
        return response;
    }
}