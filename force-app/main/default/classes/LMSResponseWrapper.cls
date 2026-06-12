public class LMSResponseWrapper {

    public Boolean success;
    public Integer statusCode;
    public List<EndUser> data;

    public class EndUser {
        public Integer LMS_EndUserId;
        public List<ServerWrapper> servers;
    }

    public class ServerWrapper {
        public Integer LMS_ServerId;
        public String SF_ServerId;
        public List<LicenseWrapper> licenses;
    }

    public class LicenseWrapper {
        public Integer moduleId;
        public String moduleName;
        public Integer licenseTypeId;
        public String licenseTypeName;
        public String dateExpires_UTC;
        public Integer limitUsageDays;
        public String licenseKey;
        public Integer volume;
        public String soNumber;
        public String soLineItemNumber;
    }
}