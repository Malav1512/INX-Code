public with sharing class ReportMetadataService {

    public static ReportMetadataResult getReportMetadata(String reportId) {

        // Updated: Base org domain URL
        String baseUrl = System.Url.getOrgDomainUrl().toExternalForm();

        // Reports Describe API
        String endpoint = baseUrl + '/services/data/v60.0/analytics/reports/' 
                          + reportId + '/describe';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setMethod('GET');
        req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new AuraHandledException(
                'Report Metadata Fetch Failed → ' + res.getBody()
            );
        }

        // Deserialize into wrapper
        return (ReportMetadataResult) JSON.deserialize(res.getBody(), ReportMetadataResult.class);
    }


    // -------- WRAPPERS ---------

    public class ReportMetadataResult {
        public String id;
        public String name;
        public String developerName;
        public ReportMetadata reportMetadata;
        public ReportExtendedMetadata reportExtendedMetadata;
    }

    public class ReportExtendedMetadata {
        public Map<String, ColumnInfo> detailColumnInfo;
        public Map<String, SummaryInfo> summaryColumnInfo;
        public List<String> groupingsAcross;
        public List<String> groupingsDown;
    }

    public class ColumnInfo {
        public String label;
        public String columnName;
        public String dataType;
    }

    public class SummaryInfo {
        public String label;
        public String dataType;
    }

    public class ReportMetadata {
        public List<Column> columns;
        public List<ReportFilter> reportFilters;
        public List<GroupBy> groupingsAcross;
        public List<GroupBy> groupingsDown;
        public ReportTypeMetadata reportTypeMetadata;
    }

    public class Column {
        public String name;
        public String label;
    }

    public class ReportFilter {
        public String column;
        public String operator;
        public String value;
    }

    public class GroupBy {
        public String name;
        public String sortOrder;
    }

    public class ReportTypeMetadata {
        public String baseObject;
        public List<RecordTypeInfo> recordTypes;
        public List<ReportJoin> joinsTo;
    }

    public class ReportJoin {
        public String joinObject;
    }

    public class RecordTypeInfo {
        public String recordTypeId;
        public String recordTypeName;
    }
}