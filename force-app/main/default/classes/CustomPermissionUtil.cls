public with sharing class CustomPermissionUtil {

    /**
     * Checks whether the current running user
     * has the given Custom Permission
     *
     * @param customPermissionDeveloperName
     * @return Boolean
     */
    //for revenue cloud custom permission
    public static Boolean hasCustomPermission() {
        
        return FeatureManagement.checkPermission('Revenue_cloud_user');
    }
}