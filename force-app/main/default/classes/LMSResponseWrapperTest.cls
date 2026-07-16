@isTest
public class LMSResponseWrapperTest {
    @isTest
    static void testWrapper() {
        LMSResponseWrapper wrapper = new LMSResponseWrapper();
        wrapper.success = true;
        wrapper.statusCode = 200;
        
        LMSResponseWrapper.EndUser endUser = new LMSResponseWrapper.EndUser();
        endUser.LMS_EndUserId = 123;
        
        LMSResponseWrapper.ServerWrapper server = new LMSResponseWrapper.ServerWrapper();
        server.LMS_ServerId = 456;
        server.SF_ServerId = 'server_id_mock';
        
        LMSResponseWrapper.LicenseWrapper lic = new LMSResponseWrapper.LicenseWrapper();
        lic.moduleId = 1;
        lic.moduleName = 'Test Module';
        lic.licenseTypeId = 2;
        lic.licenseTypeName = 'Sub';
        lic.dateExpires_UTC = '2026-12-31T23:59:59Z';
        lic.limitUsageDays = 365;
        lic.licenseKey = 'key_mock';
        lic.volume = 5;
        lic.soNumber = 'so_mock';
        lic.soLineItemNumber = 'so_line_mock';

        server.licenses = new List<LMSResponseWrapper.LicenseWrapper>{ lic };
        endUser.servers = new List<LMSResponseWrapper.ServerWrapper>{ server };
        wrapper.data = new List<LMSResponseWrapper.EndUser>{ endUser };

        String jsonStr = JSON.serialize(wrapper);
        LMSResponseWrapper deserialized = (LMSResponseWrapper) JSON.deserialize(jsonStr, LMSResponseWrapper.class);

        System.assertEquals(true, deserialized.success, 'Wrapper serialization/deserialization should preserve properties');
        System.assertEquals(123, deserialized.data[0].LMS_EndUserId, 'Wrapper EndUser details should match');
    }
}