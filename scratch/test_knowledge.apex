List<User> partnerUsers = [SELECT Id, Name, Username, Profile.Name FROM User WHERE UserType = 'PowerPartner' AND IsActive = true LIMIT 1];
if (partnerUsers.isEmpty()) {
    System.debug('No active Partner Portal User found.');
} else {
    User partnerUser = partnerUsers[0];
    System.debug('Running test as: ' + partnerUser.Name + ' (' + partnerUser.Username + ') with Profile: ' + partnerUser.Profile.Name);
    System.runAs(partnerUser) {
        try {
            KnowledgeController.KnowledgeDataWrapper result = KnowledgeController.getKnowledgeData();
            System.debug('Modules count: ' + result.modules.size());
            System.debug('Categories count: ' + result.categories.size());
            System.debug('Articles count: ' + result.articles.size());
            System.debug('Updates count: ' + result.updates.size());
        } catch (Exception e) {
            System.debug('Exception caught: ' + e.getMessage() + '\n' + e.getStackTraceString());
        }
    }
}
