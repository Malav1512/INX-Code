// Check available user licenses
List<UserLicense> licenses = [SELECT Id, Name, TotalLicenses, UsedLicenses, Status 
    FROM UserLicense WHERE Status = 'Active'];
for (UserLicense ul : licenses) {
    Integer remaining = (ul.TotalLicenses != null) ? (ul.TotalLicenses - ul.UsedLicenses) : -1;
    System.debug('License: ' + ul.Name + ' | Total: ' + ul.TotalLicenses + ' | Used: ' + ul.UsedLicenses + ' | Remaining: ' + remaining);
}
