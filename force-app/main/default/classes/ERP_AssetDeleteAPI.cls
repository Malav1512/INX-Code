@RestResource(urlMapping='/erp/asset/delete/*')
global with sharing class ERP_AssetDeleteAPI {

    @HttpDelete
    global static ERPResponse doDelete() {

        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;

        List<ResultWrapper> results = new List<ResultWrapper>();
        Set<String> serials = new Set<String>();

        try {
            // ✅ Get query param: ids
            String idsParam = req.params.get('ids');

            if (String.isBlank(idsParam)) {
                return error(res, 400, 'ids query param is required. Example: ?ids=SN001,SN002');
            }

            // Split comma-separated values
            for (String s : idsParam.split(',')) {
                if (String.isNotBlank(s)) {
                    serials.add(s.trim());
                }
            }

            if (serials.isEmpty()) {
                return error(res, 400, 'No valid serial numbers provided');
            }

            // Fetch ALI
            Map<String, Asset_Line_Item__c> aliMap = new Map<String, Asset_Line_Item__c>();
            for (Asset_Line_Item__c ali : [
                SELECT Id, SerialNumber__c, Asset__c
                FROM Asset_Line_Item__c
                WHERE SerialNumber__c IN :serials
            ]) {
                aliMap.put(ali.SerialNumber__c, ali);
            }

            List<Asset_Line_Item__c> toDelete = new List<Asset_Line_Item__c>();
            Set<Id> affectedAssets = new Set<Id>();

            for (String serial : serials) {

                if (!aliMap.containsKey(serial)) {
                    results.add(new ResultWrapper(serial, 'NOT_FOUND', null, 'No record found'));
                } else {
                    Asset_Line_Item__c ali = aliMap.get(serial);
                    toDelete.add(ali);

                    if (ali.Asset__c != null) {
                        affectedAssets.add(ali.Asset__c);
                    }

                    results.add(new ResultWrapper(serial, 'PENDING', null, null));
                }
            }

            // Delete
            if (!toDelete.isEmpty()) {

                List<Database.DeleteResult> delResults = Database.delete(toDelete, false);

                for (Integer i = 0; i < delResults.size(); i++) {
                    Database.DeleteResult dr = delResults[i];
                    String serial = toDelete[i].SerialNumber__c;

                    for (ResultWrapper rw : results) {
                        if (rw.orderId == serial && rw.status == 'PENDING') {

                            if (dr.isSuccess()) {
                                rw.status = 'DELETED';
                            } else {
                                rw.status = 'FAILED';
                                rw.error = dr.getErrors()[0].getMessage();
                            }
                        }
                    }
                }
            }

            // Update Asset Quantity
            if (!affectedAssets.isEmpty()) {

                Map<Id, Integer> countMap = new Map<Id, Integer>();

                for (AggregateResult ar : [
                    SELECT Asset__c, COUNT(Id) cnt
                    FROM Asset_Line_Item__c
                    WHERE Asset__c IN :affectedAssets
                    GROUP BY Asset__c
                ]) {
                    countMap.put((Id) ar.get('Asset__c'), (Integer) ar.get('cnt'));
                }

                List<Asset> toUpdate = new List<Asset>();

                for (Id aid : affectedAssets) {
                    Integer cnt = countMap.containsKey(aid) ? countMap.get(aid) : 0;
                    toUpdate.add(new Asset(Id = aid, Quantity = cnt));
                }

                update toUpdate;
            }

            return new ERPResponse(true, results);

        } catch (Exception e) {
            return error(res, 500, e.getMessage());
        }
    }

    // ===== Helpers =====

    private static ERPResponse error(RestResponse r, Integer code, String message) {
        r.statusCode = code;
        return new ERPResponse(false, new List<ResultWrapper>{
            new ResultWrapper(null, 'FAILED', null, message)
        });
    }

    global class ERPResponse {
        public Boolean success;
        public List<ResultWrapper> results;

        public ERPResponse(Boolean s, List<ResultWrapper> r) {
            success = s;
            results = r;
        }
    }

    global class ResultWrapper {
        public String orderId; // serial number
        public String status;
        public String sfId;
        public String error;

        public ResultWrapper(String o, String s, String id, String e) {
            orderId = o;
            status = s;
            sfId = id;
            error = e;
        }
    }
}